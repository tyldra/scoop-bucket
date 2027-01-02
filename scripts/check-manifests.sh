#!/usr/bin/env bash
# Checks each Scoop manifest before anyone installs it, reading it as text:
#   - it has version, description, homepage, license, and bin or shortcuts
#   - every download is https://github.com/tyldra/<manifest name>/releases/
#     download/v<version>/<file>: a tool downloads only from its own
#     repository, at the tag of the version the manifest names
#   - each download hashes to the SHA-256 the manifest names
#   - GitHub's attestation says that repository's release workflow built the
#     file from that tag
# The release pull requests come from the tools' release workflows, so this is
# what stands between a wrong or tampered file and everyone who runs
# scoop update.
#
# Usage: scripts/check-manifests.sh [manifest.json...]   (default: bucket/*.json)
# Needs curl, jq, sha256sum or shasum, and gh signed in (GH_TOKEN on CI).
# scripts/check-manifests.test.sh proves each check fails when it should.
set -euo pipefail

if [ $# -eq 0 ]; then
  root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
  shopt -s nullglob
  set -- "$root"/bucket/*.json
  shopt -u nullglob
  [ $# -gt 0 ] || { echo "No manifests in bucket/."; exit 0; }
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

pattern='^https://github\.com/tyldra/([a-z0-9-]+)/releases/download/(v[0-9A-Za-z.+-]+)/([A-Za-z0-9_.+-]+)$'

# Prints an error for the manifest; check returns 1 after it, so the next
# manifest is still checked.
error() {
  echo "::error file=$1::$2"
}

check() {
  local manifest=$1 name version downloads url hash expected actual repository tag archive
  name=$(basename "$manifest" .json)
  # A command-line tool has bin, an app has shortcuts; either may be per
  # architecture.
  jq -e '.version and .description and .homepage and .license
    and ([., (.architecture // {} | .[])] | any(.bin or .shortcuts))' "$manifest" >/dev/null ||
    { error "$manifest" "needs version, description, homepage, license, and bin or shortcuts"; return 1; }
  version=$(jq -r .version "$manifest")
  # url and hash at the top, or per architecture, one or a list of each; a
  # missing hash reads as null.
  downloads=$(jq -r '[., (.architecture // {} | .[])] | .[] | select(.url)
    | [([.url] | flatten), ([.hash] | flatten)] | transpose[] | "\(.[0]) \(.[1])"' "$manifest")
  [ -n "$downloads" ] || { error "$manifest" "has no download"; return 1; }
  while read -r url hash; do
    # Scoop reads a #/name ending as a rename; the address is what comes before.
    url=${url%%#*}
    [[ $url =~ $pattern ]] || { error "$manifest" "$url is not a tyldra release download"; return 1; }
    repository=${BASH_REMATCH[1]} tag=${BASH_REMATCH[2]} archive=${BASH_REMATCH[3]}
    [ "$repository" = "$name" ] ||
      { error "$manifest" "$url downloads from tyldra/$repository, not tyldra/$name"; return 1; }
    [ "$tag" = "v$version" ] ||
      { error "$manifest" "$url downloads from tag $tag, not v$version"; return 1; }
    case $hash in
      sha256:*) expected=${hash#sha256:} ;;
      *:* | null) error "$manifest" "$url needs a SHA-256 hash, not $hash"; return 1 ;;
      *) expected=$hash ;;
    esac
    expected=$(printf '%s' "$expected" | tr '[:upper:]' '[:lower:]')
    mkdir -p "$work/$name"
    # "check || failed=1" turns off set -e in here, so each failure is caught.
    curl -fsSL --retry 3 -o "$work/$name/$archive" "$url" ||
      { error "$manifest" "$url could not be downloaded"; return 1; }
    actual=$(sha256 "$work/$name/$archive")
    [ "$actual" = "$expected" ] ||
      { error "$manifest" "$url hashes to $actual, not $expected"; return 1; }
    gh attestation verify "$work/$name/$archive" --repo "tyldra/$name" \
      --source-ref "refs/tags/$tag" --signer-workflow "tyldra/$name/.github/workflows/release.yml" ||
      { error "$manifest" "$url has no attestation from tyldra/$name's release workflow at $tag"; return 1; }
    echo "$manifest: $url matches its hash and its attestation"
  done <<<"$downloads"
}

failed=0
for manifest in "$@"; do
  check "$manifest" || failed=1
done
exit "$failed"
