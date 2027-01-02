#!/usr/bin/env bash
# The one command that checks this bucket. CI runs it with --all, so a green
# local run predicts a green CI run. Installing with Scoop is CI's alone
# (scripts/test-install.ps1 changes the computer it runs on).
#
# Usage: scripts/check.sh [--all] [--list] [stage...]
#
#   stage        Run only the named stages. Default: every stage.
#   --all        Strict mode for CI: a missing tool fails the stage instead of
#                skipping it.
#   --list       Print the stages and their commands, then exit.
#   -h, --help   Show this help.
#
# Stages:
#   manifests  every manifest's fields, downloads, checksums and attestations
#              (scripts/check-manifests.sh; needs the network and gh signed in)
#   test       the cases that prove those checks fail when they should, and that
#              CI starts the right jobs (scripts/*.test.sh)
#   shell      shellcheck on every tracked shell script
#   workflows  actionlint, and zizmor on .github
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

ALL_STAGES="manifests test shell workflows"

strict=false
list_only=false
stages=()
results=()
failed=0

usage() {
  sed -n '2,/^set -euo pipefail$/p' "${BASH_SOURCE[0]}" | sed -e '$d' -e 's/^# \{0,1\}//'
}

die() {
  printf 'check.sh: %s\n' "$*" >&2
  exit 2
}

while [ $# -gt 0 ]; do
  case $1 in
    --all) strict=true ;;
    --list) list_only=true ;;
    -h | --help) usage; exit 0 ;;
    -*) die "unknown option: $1 (see --help)" ;;
    *)
      case " $ALL_STAGES " in
        *" $1 "*) stages+=("$1") ;;
        *) die "unknown stage: $1 (stages: $ALL_STAGES)" ;;
      esac
      ;;
  esac
  shift
done

if [ ${#stages[@]} -eq 0 ]; then
  # shellcheck disable=SC2206 # Intentional word splitting of a fixed list.
  stages=($ALL_STAGES)
fi

# What each stage runs, and the tools it needs.
stage_command() {
  case $1 in
    manifests) printf '%s' 'scripts/check-manifests.sh' ;;
    test) printf '%s' 'scripts/check-manifests.test.sh && scripts/ci-scope.test.sh' ;;
    shell) printf '%s' 'shellcheck --severity=style <tracked *.sh files>' ;;
    workflows) printf '%s' 'actionlint && zizmor --offline --min-severity low .github' ;;
  esac
}

stage_tools() {
  case $1 in
    manifests) printf '%s' 'curl jq gh' ;;
    test) printf '%s' 'git jq' ;;
    shell) printf '%s' 'shellcheck' ;;
    workflows) printf '%s' 'actionlint zizmor' ;;
  esac
}

if [ "$list_only" = true ]; then
  for s in $ALL_STAGES; do
    printf '%-10s %s\n' "$s" "$(stage_command "$s")"
  done
  exit 0
fi

group_start() {
  if [ "${GITHUB_ACTIONS:-}" = true ]; then printf '::group::%s\n' "$1"; else printf '\n==> %s\n' "$1"; fi
}

group_end() {
  if [ "${GITHUB_ACTIONS:-}" = true ]; then printf '::endgroup::\n'; fi
}

record() {
  # record <stage> <status> [detail]
  results+=("$(printf '%-10s %-7s %s' "$1" "$2" "${3:-}")")
  if [ "$2" = FAIL ]; then failed=$((failed + 1)); fi
}

skip_or_fail() {
  # A skip is visible and named; under --all it is a failure.
  if [ "$strict" = true ]; then
    record "$1" FAIL "$2 (required by --all)"
    printf 'error: %s: %s\n' "$1" "$2" >&2
  else
    record "$1" skip "$2"
    printf 'skip: %s: %s\n' "$1" "$2"
  fi
}

run_stage() {
  local stage=$1 tool start=$SECONDS rc=0 files=()
  for tool in $(stage_tools "$stage"); do
    if ! command -v "$tool" >/dev/null 2>&1; then
      skip_or_fail "$stage" "missing tool: $tool"
      return
    fi
  done
  group_start "$stage: $(stage_command "$stage")"
  case $stage in
    manifests) scripts/check-manifests.sh || rc=$? ;;
    test) { scripts/check-manifests.test.sh && scripts/ci-scope.test.sh; } || rc=$? ;;
    shell)
      while IFS= read -r f; do files+=("$f"); done < <(git ls-files -- '*.sh')
      if [ ${#files[@]} -gt 0 ]; then shellcheck --severity=style "${files[@]}" || rc=$?; fi
      ;;
    workflows) { actionlint && zizmor --offline --min-severity low .github; } || rc=$? ;;
  esac
  group_end
  if [ "$rc" -eq 0 ]; then
    record "$stage" ok "$((SECONDS - start))s"
  else
    record "$stage" FAIL "exit status $rc after $((SECONDS - start))s"
  fi
}

for stage in "${stages[@]}"; do
  run_stage "$stage"
done

printf '\nSummary%s\n' "$([ "$strict" = true ] && printf ' (--all)')"
for line in "${results[@]}"; do
  printf '  %s\n' "$line"
done

if [ "$failed" -gt 0 ]; then
  printf '\n%d stage(s) failed.\n' "$failed" >&2
  exit 1
fi
printf '\nAll checks passed.\n'
