#!/usr/bin/env bash
# Proves scripts/check-manifests.sh passes a correct manifest and fails one
# with a wrong checksum, a missing download, a download from another repository
# or tag, or an attestation from another repository or tag. Fixtures only: made-up manifests
# and files in a temporary folder, with curl and gh replaced by stand-ins that
# serve those files and answer as GitHub would for the attestation recorded
# with each. Needs bash and jq; no network.
#
# Usage: scripts/check-manifests.test.sh
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/served" "$work/attested"
export FIXTURES=$work

# curl -fsSL --retry 3 -o <file> <url>: copies the served file with the URL's name.
cat >"$work/bin/curl" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
while [ $# -gt 1 ]; do
  case $1 in -o) out=$2; shift ;; esac
  shift
done
cp "$FIXTURES/served/${1##*/}" "$out"
STUB

# gh attestation verify <file> --repo R --source-ref REF --signer-workflow W:
# passes only when they match what was recorded as attested for that file.
cat >"$work/bin/gh" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
[ "$1 $2" = "attestation verify" ] || exit 2
file=$3
shift 3
[ "$*" = "$(cat "$FIXTURES/attested/${file##*/}")" ] || { echo "no matching attestation" >&2; exit 1; }
STUB
chmod +x "$work/bin/curl" "$work/bin/gh"

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

# Serves a file, as the release of tyldra/<repository> at <tag> would, and
# records the attestation that release made for it.
publish() {
  local file=$1 repository=$2 tag=$3
  printf '%s %s %s\n' "$file" "$repository" "$tag" >"$work/served/$file"
  printf '%s' "--repo tyldra/$repository --source-ref refs/tags/$tag --signer-workflow tyldra/$repository/.github/workflows/release.yml" \
    >"$work/attested/$file"
}

# Writes <case>/sample.json at version 1.0.0 with an x64 and an Arm download.
manifest() {
  local case=$1 x64_url=$2 x64_hash=$3 arm_url=$4 arm_hash=$5
  mkdir -p "$work/$case"
  jq -n --arg x64_url "$x64_url" --arg x64_hash "$x64_hash" --arg arm_url "$arm_url" --arg arm_hash "$arm_hash" '{
    version: "1.0.0", description: "Stands in for a tool", homepage: "https://github.com/tyldra/sample",
    license: "Apache-2.0", bin: "sample.exe",
    architecture: {"64bit": {url: $x64_url, hash: $x64_hash}, arm64: {url: $arm_url, hash: $arm_hash}}}' \
    >"$work/$case/sample.json"
}

failures=0
# expect <case> pass|fail [message the failure must print]
expect() {
  local case=$1 want=$2 message=${3:-} output rc=0
  output=$(PATH="$work/bin:$PATH" "$here/check-manifests.sh" "$work/$case/sample.json" 2>&1) || rc=$?
  if [ "$want" = pass ] && [ "$rc" -eq 0 ]; then
    echo "ok: $case passes"
  elif [ "$want" = fail ] && [ "$rc" -ne 0 ] && grep -qF -- "$message" <<<"$output"; then
    echo "ok: $case fails: $message"
  else
    echo "FAIL: $case: wanted $want${message:+ with \"$message\"}, got exit $rc:"
    printf '%s\n' "$output" | sed 's/^/  /'
    failures=$((failures + 1))
  fi
}

release=https://github.com/tyldra/sample/releases/download/v1.0.0
publish sample-1.0.0-x86_64.zip sample v1.0.0
publish sample-1.0.0-aarch64.zip sample v1.0.0
x64=$(sha256 "$work/served/sample-1.0.0-x86_64.zip")
arm=$(sha256 "$work/served/sample-1.0.0-aarch64.zip")

manifest good "$release/sample-1.0.0-x86_64.zip" "$x64" "$release/sample-1.0.0-aarch64.zip" "sha256:$arm"
expect good pass

manifest wrong-checksum "$release/sample-1.0.0-x86_64.zip" "$x64" "$release/sample-1.0.0-aarch64.zip" "$x64"
expect wrong-checksum fail "hashes to $arm, not $x64"

publish other-1.0.0-x86_64.zip other v1.0.0
manifest wrong-repository "https://github.com/tyldra/other/releases/download/v1.0.0/other-1.0.0-x86_64.zip" \
  "$(sha256 "$work/served/other-1.0.0-x86_64.zip")" "$release/sample-1.0.0-aarch64.zip" "$arm"
expect wrong-repository fail "downloads from tyldra/other, not tyldra/sample"

publish sample-0.9.0-x86_64.zip sample v0.9.0
manifest wrong-tag "https://github.com/tyldra/sample/releases/download/v0.9.0/sample-0.9.0-x86_64.zip" \
  "$(sha256 "$work/served/sample-0.9.0-x86_64.zip")" "$release/sample-1.0.0-aarch64.zip" "$arm"
expect wrong-tag fail "downloads from tag v0.9.0, not v1.0.0"

# The right address and checksum, but a file another repository's release built.
publish sample-1.0.0-x86_64.zip other v1.0.0
manifest attested-in-another-repository "$release/sample-1.0.0-x86_64.zip" \
  "$(sha256 "$work/served/sample-1.0.0-x86_64.zip")" "$release/sample-1.0.0-aarch64.zip" "$arm"
expect attested-in-another-repository fail "has no attestation from tyldra/sample's release workflow at v1.0.0"

# The right address and checksum, but a file built from another tag.
publish sample-1.0.0-x86_64.zip sample v0.9.0
manifest attested-at-another-tag "$release/sample-1.0.0-x86_64.zip" \
  "$(sha256 "$work/served/sample-1.0.0-x86_64.zip")" "$release/sample-1.0.0-aarch64.zip" "$arm"
expect attested-at-another-tag fail "has no attestation from tyldra/sample's release workflow at v1.0.0"

manifest missing-download "$release/sample-1.0.0-missing.zip" "$x64" "$release/sample-1.0.0-aarch64.zip" "$arm"
expect missing-download fail "sample-1.0.0-missing.zip could not be downloaded"

manifest not-a-release "https://example.com/sample-1.0.0-x86_64.zip" "$x64" "$release/sample-1.0.0-aarch64.zip" "$arm"
expect not-a-release fail "is not a tyldra release download"

[ "$failures" -eq 0 ] || { echo "$failures case(s) failed."; exit 1; }
echo "All cases behave."
