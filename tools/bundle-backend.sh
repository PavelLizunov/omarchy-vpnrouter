#!/usr/bin/env bash
# Import one reviewed, successful main-branch Arch artifact. This is a release
# consistency check. It cannot create or replace an administrator's approval.
set -euo pipefail
export LC_ALL=C
fail() { printf '%s\n' "$1" >&2; exit 1; }
[[ $# == 1 && $1 =~ ^[1-9][0-9]*$ ]] || fail 'usage: tools/bundle-backend.sh <run-id>'
run_id=$1
repo=PavelLizunov/VPNRouter
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
backend="$root/backend"
[[ -d "$backend" && ! -L "$backend" ]] || fail 'missing backend directory'
work="$(mktemp -d "$root/.bundle-backend.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT

gh api "repos/$repo/actions/runs/$run_id" > "$work/run.json"
jq -e --arg repo "$repo" --arg run "$run_id" '
  (.id|tostring) == $run and .repository.full_name == $repo and .head_repository.full_name == $repo
  and .path == ".github/workflows/arch-headless.yml" and .head_branch == "main"
  and (.event == "push" or .event == "workflow_dispatch")
  and .status == "completed" and .conclusion == "success"
  and (.head_sha|test("^[a-f0-9]{40}$"))
  and (.run_number|tostring|test("^[1-9][0-9]*$")) and (.run_attempt|tostring|test("^[1-9][0-9]*$"))
' "$work/run.json" >/dev/null || fail 'expected a successful Arch package run from main'
commit=$(jq -r .head_sha "$work/run.json")
number=$(jq -r .run_number "$work/run.json")
attempt=$(jq -r .run_attempt "$work/run.json")
pkgver="0.1.0.r$number.g${commit:0:7}"
version="$pkgver-$attempt"
file="vpnrouter-headless-$version-x86_64.pkg.tar.zst"
gh run download "$run_id" -R "$repo" -n "vpnrouter-headless-arch-$version" -D "$work/artifact"
mapfile -d '' packages < <(find "$work/artifact" -name '*.pkg.tar.zst' -print0)
[[ ${#packages[@]} == 1 ]] || fail 'expected one Arch package'
pkg=${packages[0]}
[[ -f "$pkg" && ! -L "$pkg" && "${pkg##*/}" == "$file" ]] || fail 'unexpected package'
[[ -f "$pkg.sha256" && ! -L "$pkg.sha256" ]] || fail 'missing package checksum'
sha=$(sha256sum < "$pkg" | cut -d ' ' -f1)
[[ $(<"$pkg.sha256") == "$sha  $file" ]] || fail 'package checksum mismatch'

bsdtar -xOf "$pkg" .PKGINFO > "$work/info"
field() { awk -F ' = ' -v key="$1" '$1 == key {print $2}' "$work/info"; }
[[ $(field pkgname) == vpnrouter-headless && $(field arch) == x86_64 &&
   $(field pkgver) == "$version" ]] || fail 'inconsistent package metadata'
grep -Fxq 'provides = vpnrouter-headless-restricted=1' "$work/info" || fail 'unrestricted legacy package'
bsdtar -xOf "$pkg" usr/lib/vpnrouter-headless/manifest.json > "$work/manifest.json"
cmp -s "$work/manifest.json" "$work/artifact/stage/usr/lib/vpnrouter-headless/manifest.json" ||
  fail 'missing or mismatched build manifest'
jq -e --arg commit "$commit" --arg version "$pkgver" --arg attempt "$attempt" --arg number "$number" '
  .source_commit == $commit and .package_version == $version and .arch == "x86_64"
  and (.package_release|tostring) == $attempt and (.ci_run_attempt|tostring) == $attempt
  and (.ci_run_number|tostring) == $number and (.packaging_files_sha256["install-headless"]|test("^[a-f0-9]{64}$"))
' "$work/manifest.json" >/dev/null || fail 'wrong build provenance'

jq -n --arg package "$file" --arg version "$version" --arg sha256 "$sha" \
  --arg sourceCommit "$commit" --argjson ciRun "$run_id" \
  '{installPolicy:"restricted-v1", package:$package, version:$version, sha256:$sha256,
    source:"https://github.com/PavelLizunov/VPNRouter", sourceCommit:$sourceCommit, ciRun:$ciRun}' \
  > "$work/bundle.json"
# Publish metadata last. An interrupted import leaves the previous pair usable.
previous=$(jq -er '.package' "$backend/bundle.json")
[[ "$previous" =~ ^vpnrouter-headless-[A-Za-z0-9._+-]+-x86_64\.pkg\.tar\.zst$ ]] || fail 'unexpected previous filename'
if [[ -e "$backend/$file" || -L "$backend/$file" ]]; then
  [[ ! -L "$backend/$file" ]] && cmp -s "$pkg" "$backend/$file" || fail 'package version already has different bytes'
else
  mv -T -- "$pkg" "$backend/$file"
fi
mv -T -- "$work/bundle.json" "$backend/bundle.json"
if [[ "$previous" != "$file" ]]; then rm -f -- "$backend/$previous"; fi
cat "$backend/bundle.json"
