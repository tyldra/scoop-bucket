# tyldra Scoop bucket

> How do I install tyldra's tools on Windows with Scoop?

## Catalog

| Tool | Kind | What it does | Install |
| --- | --- | --- | --- |
| [Keynook](https://github.com/tyldra/keynook) | Command line | Keeps API keys in Credential Manager, on x86_64 and Arm | `scoop install keynook` |

Add the bucket once, before the first install:

```powershell
scoop bucket add tyldra https://github.com/tyldra/scoop-bucket
```

<details>
<summary>Updates</summary>

`scoop update keynook` (or `scoop update *`) keeps it up to date, and
`keynook update` runs it for you. Keynook also says when a new version is out.

</details>

<details>
<summary>Removing</summary>

To remove a tool and everything it added, use its own uninstall when it has
one, else `scoop uninstall <name>`. To remove the bucket:
`scoop bucket rm tyldra`.

</details>

<details>
<summary>What a manifest installs</summary>

Each manifest installs the release archive its tool's release workflow built
and attested, pinned by SHA-256. Command-line tools get a command in your
`PATH`, apps a Start menu shortcut.

</details>

This repository does not accept issues or pull requests; see
[CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately as
[SECURITY.md](SECURITY.md) describes.

## License

Apache-2.0, as [LICENSE](LICENSE) states.
