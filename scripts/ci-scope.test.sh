#!/usr/bin/env bash
# Proves scripts/ci-scope.sh starts the jobs a change needs and no others.
# Each case is a commit in a made-up bucket in a temporary folder. Needs git
# and jq; no network.
#
# Usage: scripts/ci-scope.test.sh
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# A hook or a worktree can point git at the real repository.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

bucket=$work/bucket-repository
mkdir -p "$bucket/bucket" "$bucket/scripts" "$bucket/tests" "$bucket/.github/workflows"
cd "$bucket"
git init --quiet
git config user.name test
git config user.email test@example.invalid
cp "$here/ci-scope.sh" scripts/
for file in scripts/check.sh scripts/test-install.ps1 tests/x64.ps1 .github/workflows/ci.yml \
  .github/workflows/ci-retry.yml .github/MAINTAINERS README.md LICENSE .gitignore .editorconfig .gitattributes; do
  echo "$file" >"$file"
done
echo '{"version": "1.0.0", "url": "x64.zip"}' >bucket/x64.json
echo '{"version": "1.0.0", "architecture": {"64bit": {}, "arm64": {}}}' >bucket/arm.json
git add .
git commit --quiet -m start
start=$(git rev-parse HEAD)

intel='["windows-2025"]'
both='["windows-2025", "windows-11-arm"]'
failures=0

# expect <case> <checks> <manifests> <fixtures> <runners> <workflows>: commits
# what the case changed, compares the answer, and goes back to the start.
expect() {
  local name=$1 want got
  want=$(printf 'checks=%s\nmanifests=%s\nfixtures=%s\nrunners=%s\nworkflows=%s' "$2" "$3" "$4" "$5" "$6")
  git add --all
  git commit --quiet --allow-empty -m "$name"
  got=$(scripts/ci-scope.sh "${base-$start}" 2>&1 | sed '/^ci-scope: .*everything is checked$/d') || true
  if [ "$got" = "$want" ]; then
    echo "ok: $name"
  else
    printf 'FAIL: %s\nwanted:\n%s\ngot:\n%s\n' "$name" "$want" "$got"
    failures=$((failures + 1))
  fi
  git reset --quiet --hard "$start"
}

expect "nothing changed" false "" false "$intel" false

echo '{"version": "1.1.0", "url": "x64.zip"}' >bucket/x64.json
expect "a manifest without an Arm download" true x64 false "$intel" false

echo '{"version": "1.1.0", "architecture": {"arm64": {}}}' >bucket/arm.json
expect "a manifest with an Arm download" true arm false "$both" false

echo '{"version": "1.0.0", "url": "new.zip"}' >bucket/new.json
expect "a new manifest" true new false "$intel" false

git mv bucket/x64.json bucket/renamed.json
expect "a renamed manifest" true renamed false "$intel" false

git rm --quiet bucket/x64.json
expect "a removed manifest" true "" false "$intel" false

git mv tests/x64.ps1 notes.md
expect "a test moved to a file no check reads" true "arm x64" true "$both" false

for file in scripts/test-install.ps1 tests/x64.ps1; do
  echo changed >"$file"
  expect "$file" true "arm x64" true "$both" false
done

for file in .github/workflows/ci-retry.yml .github/MAINTAINERS; do
  echo changed >"$file"
  expect "$file" false "" false "$intel" true
done

for file in README.md LICENSE .gitignore .editorconfig; do
  echo changed >"$file"
  expect "$file" false "" false "$intel" false
done

# The last two are on no list.
for file in .github/workflows/ci.yml scripts/check.sh scripts/ci-scope.sh .gitattributes unlisted.txt; do
  echo '# changed' >>"$file"
  expect "$file" true "arm x64" true "$both" true
done

for base in "" 0000000000000000000000000000000000000000 --all; do
  expect "base '$base'" true "arm x64" true "$both" true
done
unset base

# refuse <case> <message>: the script must fail, which fails the changes job.
refuse() {
  local output rc=0
  git add --all
  git commit --quiet -m "$1"
  output=$(scripts/ci-scope.sh "$start" 2>&1) || rc=$?
  if [ "$rc" -ne 0 ] && grep -qF -- "$2" <<<"$output"; then
    echo "ok: $1 fails"
  else
    printf 'FAIL: %s: wanted a failure with "%s", got exit %s:\n%s\n' "$1" "$2" "$rc" "$output"
    failures=$((failures + 1))
  fi
  git reset --quiet --hard "$start"
}

echo '{}' >'bucket/Bad name.json'
refuse "a manifest with another character in its name" "a manifest's name has only"

echo 'not JSON' >bucket/x64.json
refuse "a manifest that is not JSON" "jq: "

[ "$failures" -eq 0 ] || { echo "$failures case(s) failed."; exit 1; }
echo "All cases behave."
