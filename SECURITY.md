# Security policy

> How do I report a security problem, and what can this bucket reach?

## Report a problem privately

Use GitHub's private reporting:
<https://github.com/tyldra/scoop-bucket/security/advisories/new>.
If that page is unavailable, email yogeshprasad098@gmail.com instead. Do
not open a public issue. A problem in a tool itself belongs in its own security policy, such as
[keynook's](https://github.com/tyldra/keynook/security/policy).

Only the latest `main` is supported. The project has one maintainer;
response time depends on their availability.

## What the bucket can reach

A manifest tells Scoop what to download and where to put it. Scoop
installs into your own profile without administrator rights, and adds a
command to its folder in PATH or a shortcut to the Start menu. A manifest
can also hold PowerShell commands, in fields such as `pre_install` and
`post_install`. Scoop runs those with your rights, so they can change
whatever you can, and CI does not refuse them. What a tool does once it
runs, its own README describes.

Each manifest names a release archive by URL and SHA-256. Scoop refuses a
download whose hash differs, so a changed archive cannot install. The hash
comes from the release workflow of the tool's own repository, which also
attests the archive: `gh attestation verify <archive> --repo tyldra/<name>`
shows where it was built. Before a manifest merges, CI checks that each
download comes from its own tool's release at the manifest's version,
matches its hash and carries that release's attestation.

## Repository automation

The repository holds no secrets. CI checks run with a read-only token,
which also reads attestations and pull requests. `pull-requests` reads pull
requests too, to check who changes protected files. Four jobs can do more:

- `dependabot-auto-merge` merges and comments on Dependabot's pull
  requests.
- `ci-retry` re-runs the failed jobs of a CI run.
- `waiting`, in CI, starts `spare-runners` when a maintainer's own pull
  request waits for a machine.
- `spare-runners` cancels that run and starts it again.

A repeated run of a maintainer's own pull request can use machines of
Blacksmith, another company, with the same read-only token. Actions are
pinned to full commit SHAs, and Dependabot proposes updates weekly.

The repository's rules live in its GitHub settings. Only collaborators,
the release automation and Dependabot can open issues, pull requests or
comments; everyone else can read. Every change, an admin's included,
reaches `main` through a pull request that passes CI, and
`protected-files` fails a pull request from anyone but the maintainers in
`.github/MAINTAINERS` that changes workflows, scripts, tests or policies.
Nobody may force-push or delete `main`. Secret
scanning runs with push protection.
