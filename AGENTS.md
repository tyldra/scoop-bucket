# Agent guidance

> How should an agent work in this repository?

The user's instructions in the conversation override this file.

## What this is

The Scoop bucket for tyldra's tools on Windows: `scoop bucket add tyldra
https://github.com/tyldra/scoop-bucket`, then `scoop install <name>`. It
holds one manifest per tool, command line or app, as `bucket/<name>.json`.
The bucket accepts no outside issues or pull requests; `CONTRIBUTING.md`
says so and holds the maintainer workflow.

## Profile

Visibility public, collaboration off, kind other (a Scoop bucket), platform
Windows on x64 and Arm. It is a release channel of each tool it lists, which
publishes to it from its own release workflow.

## Rules

- A manifest's URLs, version and hashes come from the tool's release
  workflow, which opens the pull request that updates it. Never type or
  guess a hash.
- Manifests install prebuilt release archives; nothing builds here.
- A tool with its own uninstall has `tests/<name>.ps1`, which CI runs after
  installing it; it must remove the tool, its shim, its download and the
  bucket.
- Never run `scripts/test-install.ps1` or `tests/*.ps1`: they install and
  remove programs, and a tool's uninstall deletes its data. Only CI runs them.

## Commands

| Purpose | Command |
| --- | --- |
| Everything CI runs on Linux | `./scripts/check.sh` (`--list` shows the stages; one stage: `./scripts/check.sh test`). A missing tool is skipped and named; CI runs `--all`, where a skip fails |
| Check manifests: fields, release address, hash, attestation | `./scripts/check-manifests.sh [bucket/<name>.json]` (needs `gh` signed in) |
| Prove those checks fail when they should | `./scripts/check-manifests.test.sh` |

Run `./scripts/check.sh` once before saying the work is done.

## Where things live

| Question | Owner |
| --- | --- |
| What is in the bucket? | `README.md`, the catalog; install steps are in each tool's own README |
| How does a change land? | `CONTRIBUTING.md` |
| How are security problems reported? | `SECURITY.md` |
| What does CI check? | `.github/workflows/ci.yml`, `scripts/check.sh`, `scripts/test-install.ps1` |
| Who may change workflows, scripts, tests and policies? | the logins in `.github/MAINTAINERS`; `.github/workflows/pull-requests.yml` (`protected-files`) fails anyone else's pull request |
| How do Dependabot's pull requests land? | `.github/workflows/dependabot-auto-merge.yml` merges minor and patch updates hourly once `check` passes, and comments on a major one for a maintainer |
| What happens when CI fails for an outside reason? | `.github/workflows/ci-retry.yml` re-runs the failed jobs once |
| What must pass before a pull request merges? | the `main` ruleset in GitHub settings: CI's `check` job |
| Which GitHub settings and rules apply? | GitHub, under Settings; the repository keeps no copy |

## Owner decisions

- GitHub's "Allow auto-merge" setting is on: each tool's release opens its
  manifest's pull request and arms auto-merge, so it merges once `check`
  passes. Merging a release pull request by hand is publishing and needs an
  explicit request.
- `ci-retry` re-runs a failed `ci` run once, after five minutes, so an
  outside outage does not leave a release pull request red. A second failure
  stays red.

## Commits and writing

Subjects use `type(scope): summary` as `CONTRIBUTING.md` describes. No AI
attribution in commits, pull requests or issues: no `Co-authored-by` or
`Assisted-by` naming Claude, Cursor, Copilot or any model, and no
"Generated with" lines; strip any a tool adds. Commits, pushes of a work
branch, and pull requests merged through `check` need the user's request,
in the conversation or in standing instructions such as an automatic mode.
A squash merge passes `--subject "<title> (#<number>)"` and `--body`.
Rewriting history, deleting branches and changing GitHub settings need a
request in the conversation. Documents are plain and specific:
sentence-case headings, no em dashes, no badges or emoji, no claims beyond
what was verified.

## Skills

Before changing a script or a workflow, load `engineering-judgment` if your
setup has it; to review a change, `code-review`. Everyday skills (Git,
GitHub, CI, writing, this file) come from your own setup.
