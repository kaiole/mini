# mini

A small, fast app launcher for macOS. Find apps, System Settings
pages and folders you choose.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/mini.png">
  <img src="docs/mini.svg" alt="mini showing the same results for “screen” in five different themes">
</picture>

## Install

Requires macOS 26, Swift 6.2 or later and the macOS 26 SDK or newer.
Both methods build and sign mini on your Mac. No paid Apple Developer
membership is needed.

The free Command Line Tools for Xcode 26 or later are enough. If you
don't already have them or Xcode 26 or later, run `xcode-select --install`
and finish the installation before continuing.

### Homebrew

Homebrew installs a tagged [release](https://github.com/kaiole/mini/releases),
which may not include the latest changes on `main`.

```sh
brew install kaiole/tap/mini
mini
```

To upgrade, quit mini, run `brew upgrade kaiole/tap/mini`, then run
`mini` again. To uninstall, quit mini and run `brew uninstall kaiole/tap/mini`.
Your configuration files and [learned preferences](docs/spec/search.md#order)
stay in place.

### Build from source

If mini is running, type `quit mini` and press **Return** first. Otherwise
opening the new build can bring up the old copy's panel.

For the latest changes on `main`:

```sh
git clone https://github.com/kaiole/mini.git
cd mini
./build-app
open build/mini.app
```

## First launch

mini opens with an empty search field. Type `saf` to find Safari and
press **Return** to open it or bring it forward. Use **↑** or **Control-P**
to move up one result and **↓** or **Control-N** to move down one result.
Press **Escape** to dismiss mini.

You can also open [System Settings](docs/spec/settings.md) pages
(`disk space` for Storage), run [system commands](docs/spec/system.md)
or use [Caffeine](docs/spec/caffeine.md) to prevent idle sleep.

**Command-Space** toggles mini. If Spotlight uses that shortcut, turn
it off under **System Settings → Keyboard → Keyboard Shortcuts → Spotlight**
or [choose another shortcut](#configuration) for mini.

There's no Dock or menu bar icon. Run `mini` again or reopen `mini.app`
to show the panel without a shortcut. Type `quit mini` and press **Return**
to exit.

## Configuration

Type `config` and press **Return** to open `~/.config/mini/` in Finder.
mini reads two optional files there: `config.toml` for shortcuts, launch
at login and search, and `theme.toml` for appearance.

To keep **Command-Space** for Spotlight, create `config.toml` with an
unused shortcut. You can also give apps and folders short names to
type. Use the app's full display name or the folder's path:

```toml
[general]
hotkey = "ctrl+opt+k"

[aliases]
b = "Safari"

[folders]
dl = "~/Downloads"
```

Changes take effect on save. Press **Control-Option-K** to open mini.
Type `b` and Safari should come up first. Press **Return** to open it.
Try `dl` the same way to open Downloads in Finder.

By default, mini [ranks matches](docs/spec/search.md#order) using your
past choices. It stores queries with their selected results on your Mac.
To turn off learning, set `learn_preferences = false` in the
`[search]` section of `config.toml`.

Use the reference for your build. If mini finds an unknown setting,
it rejects the whole file.

- **Homebrew:** See the [v0.1.0 reference](https://github.com/kaiole/mini/blob/v0.1.0/docs/spec/README.md#files).
- **Built from `main`:** See [configuration](docs/spec/configuration.md),
  [aliases and folder shortcuts](docs/spec/shortcuts.md) and
  [appearance](docs/spec/appearance.md). This version also supports
  [app filters](docs/spec/configuration.md#applications) and
  [folder search patterns](docs/spec/configuration.md#folder-search).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for project scope, bug reports
and pull requests.

## License

[MIT](LICENSE)
