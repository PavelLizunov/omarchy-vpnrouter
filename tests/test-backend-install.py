"""Offline desktop and CI handoff using synthetic data and inert tool doubles."""
import hashlib
import io
import json
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
VERSION = '0.1.0.r42.gabcdef0-1'
FILE = f'vpnrouter-headless-{VERSION}-x86_64.pkg.tar.zst'
DATA = b'desktop package fixture\n'
PIN = hashlib.sha256(DATA).hexdigest()
REPO = 'PavelLizunov/VPNRouter'
COMMIT = 'abcdef0' + '0' * 33


def script(path, body):
    path.write_text('#!/usr/bin/bash\nset -eu\n' + body)
    path.chmod(0o755)


class InstalledPackageTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.backend = self.root / 'backend'
        self.backend.mkdir()
        (self.root / 'bin').mkdir()
        self.tool = self.root / 'bin/vpnrouter-backend'
        self.pkg = self.backend / FILE
        self.pkg.write_bytes(DATA)
        self.pin = self.root / 'approval'
        self.pin.write_text(PIN + '\n')
        self.bundle = self.backend / 'bundle.json'
        self.metadata = dict(package=FILE, version=VERSION, sha256=PIN, installPolicy='restricted-v1')
        self.bundle.write_text(json.dumps(self.metadata))
        self.version = self.root / 'version'
        self.runtime = self.root / 'runtime'
        self.helper = self.root / 'installer'
        script(self.helper, 'exit 99\n')
        self.double('pacman', '[[ "$*" == "-Q vpnrouter-headless" && -f version ]] || exit 1\n'
                              'echo "vpnrouter-headless $(cat version)"')
        self.double('pkexec', 'printf "%s\\n" "$@" > arguments\ncat > received\n'
                              'if [[ -e exit-code ]]; then exit "$(cat exit-code)"; fi\n'
                              f'echo {VERSION} > version\ntouch runtime')
        self.double('systemctl', 'echo "$*" > systemctl-call')
        self.double('getcap', 'echo "$1 cap_net_admin,cap_net_raw=ep"')
        self.double('vercmp', 'if [[ "$1" == "$2" ]]; then echo 0; elif [[ "$1" == newer ]]; then echo 1; else echo -1; fi')
        self.double('stat', '''case "$2" in
    %u:%a) if [[ -e writable ]]; then echo 0:777; else echo 0:755; fi ;;
    %u:%G:%a) if [[ -e legacy ]]; then echo 0:root:755; else echo 0:wheel:750; fi ;;
    *) exec /usr/bin/stat "$@" ;;
esac''')
        source = (ROOT / 'bin/vpnrouter-backend').read_text()
        for binary in ('pacman', 'pkexec', 'systemctl', 'vercmp', 'getcap', 'stat'):
            source = source.replace('/usr/bin/' + binary, str(self.root / binary))
        for old, new in [('/usr/lib/vpnrouter/install-headless', self.helper),
                         ('/etc/vpnrouter-headless.sha256', self.pin),
                         ('/usr/lib/vpnrouter-headless/runtime/sing-box', self.runtime)]:
            source = source.replace(old, str(new))
        self.assertNotIn('/usr/bin/pkexec', source)
        self.tool.write_text(source)
        self.tool.chmod(0o755)

    def double(self, name, body):
        script(self.root / name, body)

    def call(self, action, expected=0):
        proc = subprocess.run([self.tool, action], cwd=self.root, capture_output=True, text=True,
                              timeout=5, env={'PATH': '/usr/bin', 'HOME': str(self.root)})
        self.assertEqual(proc.returncode, expected, proc.stderr)
        return json.loads(proc.stdout) if action == 'check' else None

    def blocked(self):
        self.assertEqual(self.call('check')['state'], 'approval_required')
        self.call('install', 3)
        self.assertFalse((self.root / 'arguments').exists())

    def test_missing_stale_or_writable_approval_never_prompts(self):
        self.pin.unlink()
        self.blocked()
        self.pin.write_text('0' * 64 + '\n')
        self.blocked()
        self.pin.write_text(PIN)
        (self.root / 'writable').touch()
        self.blocked()

    def test_legacy_or_missing_package_and_absent_helper(self):
        self.bundle.write_text(json.dumps(dict(self.metadata, installPolicy='blocked-legacy')))
        self.blocked()
        self.bundle.write_text(json.dumps(self.metadata))
        self.pkg.unlink()
        self.blocked()
        self.pkg.write_bytes(DATA)
        self.helper.unlink()
        self.blocked()
        self.bundle.unlink()
        self.assertEqual(self.call('check')['state'], 'unbundled')

    def test_only_bytes_go_to_the_installed_verifier(self):
        self.assertEqual(self.call('check')['state'], 'missing')
        self.assertFalse((self.root / 'arguments').exists())
        self.call('install')
        self.assertEqual((self.root / 'arguments').read_text().splitlines(),
                         ['--disable-internal-agent', str(self.helper)])
        self.assertEqual((self.root / 'received').read_bytes(), DATA)
        self.assertEqual((self.root / 'systemctl-call').read_text().strip(), '--user daemon-reload')
        self.assertEqual(self.call('check')['state'], 'current')
        self.pin.unlink()
        self.assertEqual(self.call('check')['state'], 'current')

    def test_existing_version_alone_is_insufficient(self):
        self.version.write_text(VERSION)
        self.runtime.touch()
        (self.root / 'legacy').touch()
        self.assertEqual(self.call('check')['state'], 'outdated')
        self.call('install', 1)
        self.assertFalse((self.root / 'systemctl-call').exists())
        self.version.write_text('newer')
        self.assertEqual(self.call('check')['state'], 'approval_required')
        (self.root / 'legacy').unlink()
        self.assertEqual(self.call('check')['state'], 'current')
        self.version.write_text('older')
        self.assertEqual(self.call('check')['state'], 'outdated')

    def test_cancellation_error_and_unconfirmed_version(self):
        for status in (126, 1, 0):
            with self.subTest(status=status):
                (self.root / 'exit-code').write_text(str(status))
                self.call('install', status or 1)
                self.assertFalse((self.root / 'systemctl-call').exists())
                self.assertEqual(self.call('check')['state'], 'missing')


class BundleImportTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        (self.root / 'tools').mkdir()
        self.tool = self.root / 'tools/bundle-backend.sh'
        shutil.copy2(ROOT / 'tools/bundle-backend.sh', self.tool)
        self.backend = self.root / 'backend'
        self.backend.mkdir()
        self.old = self.backend / 'vpnrouter-headless-1-x86_64.pkg.tar.zst'
        self.old.write_bytes(DATA)
        self.bundle = self.backend / 'bundle.json'
        self.original = json.dumps({'package': self.old.name})
        self.bundle.write_text(self.original)
        self.artifacts = self.root / 'fixture'
        self.pkg = self.artifacts / 'pkgbuild' / FILE
        self.pkg.parent.mkdir(parents=True)
        self.manifest = self.artifacts / 'stage/usr/lib/vpnrouter-headless/manifest.json'
        self.manifest.parent.mkdir(parents=True)
        self.run = dict(id=543, head_repository={'full_name': REPO}, repository={'full_name': REPO},
                        head_branch='main', head_sha=COMMIT, path='.github/workflows/arch-headless.yml',
                        event='push', status='completed', conclusion='success', run_number=42, run_attempt=1)
        script(self.root / 'gh', f'''if [[ "$*" == "api repos/{REPO}/actions/runs/543" ]]; then
    cat run.json
else
    [[ "$1 $2 $3 $4 $5 $6 $7 $8" == "run download 543 -R {REPO} -n vpnrouter-headless-arch-{VERSION} -D" ]]
    cp -r fixture "$9"
fi''')
        if not shutil.which('bsdtar'):
            script(self.root / 'bsdtar', 'exec /usr/bin/tar "$@"')
        self.package()

    def package(self, *, source=COMMIT, marker=True):
        self.manifest.write_text(json.dumps(dict(source_commit=source, arch='x86_64', package_release='1',
            ci_run_number='42', ci_run_attempt='1', package_version=VERSION.rsplit('-', 1)[0],
            packaging_files_sha256={'install-headless': PIN})))
        meta = f'pkgname = vpnrouter-headless\narch = x86_64\npkgver = {VERSION}\n'
        if marker:
            meta += 'provides = vpnrouter-headless-restricted=1\n'
        with tarfile.open(self.pkg, 'w') as archive:
            for name, data in [('.PKGINFO', meta.encode()), ('usr/lib/vpnrouter-headless/manifest.json', self.manifest.read_bytes())]:
                info = tarfile.TarInfo(name)
                info.size = len(data)
                archive.addfile(info, io.BytesIO(data))
        self.digest = hashlib.sha256(self.pkg.read_bytes()).hexdigest()
        Path(str(self.pkg) + '.sha256').write_text(f'{self.digest}  {FILE}\n')

    def invoke(self, **run):
        (self.root / 'run.json').write_text(json.dumps(dict(self.run, **run)))
        return subprocess.run([self.tool, '543'], cwd=self.root, timeout=10, capture_output=True, text=True,
                              env={'PATH': str(self.root) + ':/usr/bin', 'HOME': str(self.root)})

    def rejected(self, **run):
        self.assertNotEqual(self.invoke(**run).returncode, 0)
        self.assertEqual(self.bundle.read_text(), self.original)
        self.assertEqual(self.old.read_bytes(), DATA)
        self.assertFalse((self.backend / FILE).exists())

    def test_matching_arch_artifact_imported(self):
        result = self.invoke()
        self.assertEqual(result.returncode, 0, result.stderr)
        metadata = json.loads(self.bundle.read_text())
        self.assertEqual(metadata['installPolicy'], 'restricted-v1')
        self.assertEqual(metadata['sourceCommit'], COMMIT)
        self.assertEqual(metadata['sha256'], self.digest)
        self.assertEqual((self.backend / FILE).read_bytes(), self.pkg.read_bytes())
        self.assertFalse(self.old.exists())

    def test_unrelated_or_failed_ci_run_preserves_previous_pair(self):
        for override in [dict(head_branch='draft'), dict(conclusion='failure'), dict(path='other.yml'),
                         dict(head_repository={'full_name': 'example/other'}), dict(event='pull_request')]:
            with self.subTest(override=override):
                self.rejected(**override)

    def test_wrong_source_legacy_missing_and_duplicate_artifacts(self):
        self.package(source='0' * 40)
        self.rejected()
        self.package(marker=False)
        self.rejected()
        self.package()
        self.manifest.write_text('{}')
        self.rejected()
        self.package()
        self.pkg.write_bytes(DATA)
        self.rejected()
        self.package()
        (self.artifacts / 'duplicate.pkg.tar.zst').touch()
        self.rejected()


if __name__ == '__main__':
    unittest.main(verbosity=2)
