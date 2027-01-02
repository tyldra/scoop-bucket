# Contributing

> Does this bucket accept contributions, and how do its own changes land?

This repository is published for reading and use. It does not accept
issues, pull requests or feature requests. A problem with a tool goes to
that tool's own repository, linked in the [README](README.md). Report
security problems privately as described in [SECURITY.md](SECURITY.md).

## For maintainers

Each release of a tool that ships here opens a pull request that writes its
manifest, `bucket/<name>.json`, and merges it once CI passes. To change a
manifest, edit the script that prints it in the tool's repository; the next
release brings the change here. Never edit a URL or hash by hand.

### Adding a tool

Any tyldra tool, command line or app, gets here the same way:

1. Its release attaches a `.zip` (or an installer Scoop can unpack) for x64,
   and for Arm when it has one, each with a build provenance attestation.
2. Its release writes a manifest with `version`, `description`, `homepage`,
   `license`, and `url` and `hash` (under `architecture` for `64bit` and
   `arm64`): `bin` for a command-line tool, `shortcuts` for an app, both for
   an app with a command. An app that keeps settings beside itself lists them
   in `persist`.
3. A job in its release opens the pull request through the tyldra-release app
   and arms auto-merge, as the jobs for tyldra/homebrew-tools do. The job
   runs in the tool's `release` environment, which only `v*` tags can use
   and which holds the app's `TAP_APP_PRIVATE_KEY` secret. Its
   `TAP_APP_CLIENT_ID` is a variable of the organization, which the tool's
   repository needs access to. The bucket itself holds no secrets.
4. When it has its own uninstall, it also gets `tests/<name>.ps1` here, which
   CI runs after installing it: it must remove the tool, its shims, its
   download and this bucket. Without one, CI checks `scoop uninstall`.
5. A row in `README.md`, under Catalog, once its first release is here.

winget takes no repository here: a tool's release sends its manifests to
microsoft/winget-pkgs. Install scripts (PowerShell, cmd) ship with the tool's
own releases.

### Checking a change

`./scripts/check.sh` runs what CI runs on Linux; `--list` shows its
stages. `manifests` checks every manifest: Scoop's fields, and each
download coming from its own tool's release at the manifest's version,
matching its hash and carrying GitHub's attestation from that release
(`scripts/check-manifests.sh`, which needs `gh` signed in). `test` proves
those checks fail on a wrong checksum, repository or tag, with made-up
manifests (`scripts/check-manifests.test.sh`), and that CI starts the
jobs a change needs (`scripts/ci-scope.test.sh`). `shell` runs
shellcheck, and `workflows` actionlint and zizmor.

In CI, the `manifests` job runs those first three stages, and
`workflows` runs the last when `.github` changes. `install` installs each
manifest a pull request changes on Windows, and on Arm when it has an Arm
download, checks its commands and shortcuts, then removes it
(`scripts/test-install.ps1`). When a script, a test, the workflow or a
file `scripts/ci-scope.sh` does not know changes, it first does the same,
with an update between, for a made-up command-line tool and app. A pull request that changes none of these
starts no Windows runner. Never run `scripts/test-install.ps1` or
`tests/*.ps1` yourself: they install and remove programs. `changes`
decides which jobs run (`scripts/ci-scope.sh`; a file it does not know
starts all of them), and `check` passes only when every job passed or
was rightly skipped. The `main` ruleset requires `check` and
`protected-files`. When a `ci` run fails, `ci-retry` waits five minutes
and re-runs its failed jobs once. Jobs that GitHub had no machine for
start again for two hours. In a maintainer's own pull request `waiting`
looks after one minute for jobs without a machine, and `spare-runners`
moves them to Blacksmith.

### Files only maintainers change

Only the logins in `.github/MAINTAINERS` may open a pull request that
changes `.github/`, `scripts/`, `tests/`, `.gitattributes`, LICENSE,
SECURITY.md, CONTRIBUTING.md or AGENTS.md; `protected-files`
(`.github/workflows/pull-requests.yml`) fails anyone else's. Dependabot
may update action pins in `.github/workflows/` while every commit is its
own. The release pull requests change `bucket/<name>.json`, which stays
open.

Every change lands by pull request, squash-merged with the pull request
title as the commit subject. Release pull requests merge by auto-merge once
the required checks pass. Dependabot's pull requests for the workflow actions land
through `dependabot-auto-merge` as in the other tyldra repositories: minor
and patch updates merge once the required checks pass, and a major one waits for a
maintainer. Subjects use `type(scope): summary`, such as
`feat(keynook): update to 0.10.0`: lowercase, imperative, no trailing
period, the scope being the manifest's name, left out for changes to the
bucket itself.
