# Agent guidance

> How should an agent work in this repository?

## What this is

The Scoop bucket for tyldra's tools on Windows: `scoop bucket add tyldra
https://github.com/tyldra/scoop-bucket`, then `scoop install <name>`. It
holds one manifest per tool, command line or app, as `bucket/<name>.json`.
The bucket accepts no outside issues or pull requests; `CONTRIBUTING.md`
says so and holds the maintainer workflow.

## Profile

Visibility public, collaboration off, kind other (a Scoop bucket).

## Rules

- A manifest's URLs, version and hashes come from the tool's release
  workflow, which opens the pull request that updates it. Never type or
  guess a hash.
- Manifests install prebuilt release archives; nothing builds here.
- A tool with its own uninstall has `tests/<name>.ps1`, which CI runs after
  installing it; it must remove the tool, its shim, its download and the
  bucket.

## Where things live

| Question | Owner |
| --- | --- |
| What is in the bucket? | `README.md`, the catalog; install steps are in each tool's own README |
| How does a change land? | `CONTRIBUTING.md` |
| How are security problems reported? | `SECURITY.md` |
| What does CI check? | `.github/workflows/ci.yml`, `scripts/test-install.ps1` |
| How do Dependabot's pull requests land? | `.github/workflows/dependabot-auto-merge.yml` |
| What happens when CI fails for an outside reason? | `.github/workflows/ci-retry.yml` re-runs the failed jobs once |
| What must pass before a pull request merges? | the `main` ruleset in GitHub settings: CI's `check` job |
| Which GitHub settings and rules apply? | GitHub, under Settings; the repository keeps no copy |

## Commits and writing

Subjects use `type(scope): summary` as `CONTRIBUTING.md` describes. No AI
attribution in commits, pull requests or issues: no `Co-authored-by` or
`Assisted-by` naming Claude, Cursor, Copilot or any model, and no
"Generated with" lines; strip any a tool adds. Commits, pushes of a work
branch, and pull requests merged through `check` need the user's request,
in the conversation or in standing instructions such as an automatic mode.
Rewriting history, deleting branches and changing GitHub settings need a
request in the conversation. Documents are plain and specific:
sentence-case headings, no em dashes, no badges or emoji, no claims beyond
what was verified.

## Skills

Before changing a script or a workflow, load `engineering-judgment` from
`~/.agents/skills/`; to review a change, `code-review`. Everyday skills (Git,
GitHub, CI, writing, this file) come from your own setup.
