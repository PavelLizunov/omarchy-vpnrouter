// A published plugin version must identify one installable runtime payload.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {execFileSync} = require('node:child_process');
const repo = path.join(__dirname, '..');
const git = (...args) => execFileSync('git', args, {cwd: repo, encoding: 'utf8'}).trim();
// The existing CI checkout is shallow; fetch only release tags, without rewriting them.
if (process.env.GITHUB_ACTIONS === 'true') {
  git('fetch', '--quiet', '--depth=1', 'origin', 'refs/tags/v*:refs/tags/v*');
}
const version = JSON.parse(fs.readFileSync(path.join(repo, 'manifest.json'), 'utf8')).version;
const versionPattern = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-r([1-9]\d*))?$/;
assert.match(version, versionPattern, 'Use a three-part plugin version with an optional -rN revision');
const versionParts = value => versionPattern.exec(value.replace(/^v/, '')).slice(1)
  .map(part => part === undefined ? Number.POSITIVE_INFINITY : Number(part));
const compare = (a, b) => {
  const left = versionParts(a);
  const right = versionParts(b);
  for (let i = 0; i < left.length; i++) if (left[i] !== right[i]) return left[i] - right[i];
  return 0;
};
assert(compare('2.51.4-r2', 'v2.51.4-r10') < 0, 'Rolling revisions must compare numerically');
assert(compare('2.51.4-r2', 'v2.51.4') < 0, 'The stable version must follow its rolling candidates');
assert(compare('2.51.4-r2', 'v2.51.3') > 0, 'A new patch candidate must follow the previous stable patch');
const released = git('tag', '--list', 'v*').split('\n').filter(tag => versionPattern.test(tag.slice(1)));
assert(released.length, 'Release tags are required; fetch origin release tags before running locally');
const latest = released.sort(compare).at(-1);
assert(compare(version, latest) >= 0, `Plugin ${version} is older than released ${latest}`);
const tag = 'v' + version;
if (released.includes(tag)) {
  const changed = git('diff', '--name-only', tag, '--', 'manifest.json', 'BarWidget.qml',
    'Panel.qml', 'Service.qml', 'setup', 'bin', 'lib', 'locales', 'ui', 'assets', 'backend',
    ':(exclude,glob)**/*.md');
  assert.equal(changed, '', `Runtime differs from published ${tag}; advance manifest.json version:\n${changed}`);
}
if (process.env.GITHUB_REF_TYPE === 'tag') {
  assert.equal(process.env.GITHUB_REF_NAME, tag, 'Release tag must match manifest.json version');
  const bundle = JSON.parse(fs.readFileSync(path.join(repo, 'backend/bundle.json'), 'utf8'));
  assert.equal(bundle.installPolicy, 'restricted-v1', 'Import the coordinated restricted Arch package before release');
  assert(Number.isSafeInteger(bundle.ciRun) && bundle.ciRun > 0 && !bundle.localBuild,
    'Replace the private build with the verified main-branch Arch artifact before release');
  assert.match(bundle.version, /^0\.1\.0\.r[1-9]\d*\.g[a-f0-9]{7}-[1-9]\d*$/);
  assert.equal(bundle.package, `vpnrouter-headless-${bundle.version}-x86_64.pkg.tar.zst`);
  const pkg = path.join(repo, 'backend', bundle.package);
  assert(fs.lstatSync(pkg).isFile(), 'An ordinary package file is required');
  assert.equal(require('node:crypto').createHash('sha256').update(fs.readFileSync(pkg)).digest('hex'), bundle.sha256);
}
console.log(`PASS: plugin ${version} has a distinct runtime identity; latest release is ${latest}`);
