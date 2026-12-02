# tyldra Scoop bucket

> How do I install tyldra's tools on Windows with Scoop?

```powershell
scoop bucket add tyldra https://github.com/tyldra/scoop-bucket
scoop install <name>
```

After that, `scoop update <name>` (or `scoop update *`) keeps it up to date.

## What's here

The manifests in `bucket/`; each tool's own README says whether it comes
through Scoop. Command-line tools get a command in your `PATH`, apps a Start
menu shortcut.

Each manifest installs the release archive its tool's release workflow built
and attested, pinned by SHA-256. To remove a tool and everything it added,
use its own uninstall when it has one, else `scoop uninstall <name>`. To
remove the bucket: `scoop bucket rm tyldra`.

This repository does not accept issues or pull requests; see
[CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately as
[SECURITY.md](SECURITY.md) describes.

## License

Apache-2.0, as [LICENSE](LICENSE) states.
