#!/usr/bin/env bash
# Decides what CI checks for a change, from the files it touches. CI's "changes"
# job runs it; run it yourself to see what CI will run for your commits:
#
#   scripts/ci-scope.sh origin/main
#
# It compares <base> with HEAD and prints one line for each answer:
#   checks     true when the manifests, and the scripts that check them, are checked
#   manifests  the manifests to install on Windows, by name
#   fixtures   true when the made-up tool and app are installed too
#   runners    the Windows runners to install on, as JSON; Arm only when needed
#   workflows  true when the workflows are checked
#
# An empty or unknown <base> means "check everything". So does a path that no
# list below names: add it to a list rather than let it skip checks.
# scripts/ci-scope.test.sh holds the cases; add one with every list entry.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

base=${1:-}
checks=false fixtures=false workflows=false full=false
manifests=()

if git rev-parse --verify --quiet --end-of-options "$base^{commit}" >/dev/null; then
  # A moved file counts at both its old and its new place.
  files=$(git -c core.quotePath=false diff --name-only --no-renames "$base" HEAD --)
else
  echo 'ci-scope: the base is unknown, so everything is checked' >&2
  files=""
  full=true
fi

while IFS= read -r file; do
  case $file in
    "") ;;
    # What decides or runs the checks.
    .github/workflows/ci.yml | scripts/check.sh | scripts/ci-scope.sh) full=true ;;
    bucket/*.json)
      checks=true
      # A removed manifest leaves nothing to install.
      if [ -e "$file" ]; then manifests+=("$file"); fi
      ;;
    scripts/* | tests/*) checks=true fixtures=true ;;
    .github/*) workflows=true ;;
    # Files no check reads.
    *.md | LICENSE | .gitignore | .editorconfig) ;;
    *)
      echo "ci-scope: no list names $file, so everything is checked" >&2
      full=true
      ;;
  esac
done <<<"$files"

if [ "$full" = true ]; then checks=true fixtures=true workflows=true; fi
# A script or test that changed can break any manifest's install.
if [ "$fixtures" = true ]; then
  shopt -s nullglob
  manifests=(bucket/*.json)
fi

names=""
arm=$fixtures
for file in ${manifests[@]+"${manifests[@]}"}; do
  name=${file#bucket/}
  name=${name%.json}
  if [[ ! $name =~ ^[a-z0-9-]+$ ]]; then
    echo "ci-scope: $file: a manifest's name has only a-z, 0-9 and -" >&2
    exit 1
  fi
  names+="${names:+ }$name"
  # A manifest that is not JSON fails here, and so fails the run.
  has_arm=$(jq '.architecture.arm64 != null' "$file")
  if [ "$has_arm" = true ]; then arm=true; fi
done

runners='["windows-2025"]'
if [ "$arm" = true ]; then runners='["windows-2025", "windows-11-arm"]'; fi
printf 'checks=%s\nmanifests=%s\nfixtures=%s\nrunners=%s\nworkflows=%s\n' \
  "$checks" "$names" "$fixtures" "$runners" "$workflows"
