# mini

A small, fast app launcher for macOS.

![mini showing results for “screen”](docs/mini.png)

## Install

Requires macOS 26, Swift 6.2 or later and the macOS 26 SDK or newer
(included with Xcode 26 or later). Both methods build and sign mini
on your Mac.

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

From the repository root:

```sh
./build-app
open build/mini.app
```

## First launch

mini opens with an empty search field. Type `saf` to find Safari and
press **Return** to open it or bring it forward. Use **↑** and **↓**
to select another result or **Escape** to dismiss mini.

You can also open [System Settings](docs/spec/settings.md) pages
(`disk space` for Storage), run [system commands](docs/spec/system.md)
or use [Caffeine](docs/spec/caffeine.md) to keep your Mac awake.

**Command-Space** toggles mini. If Spotlight uses that shortcut, turn
it off under **System Settings → Keyboard → Keyboard Shortcuts → Spotlight**
or [choose another shortcut](#configuration) for mini.

There's no Dock or menu bar icon. Run `mini` again or reopen `mini.app`
to show the panel without a shortcut. Type `quit mini` and press **Return**
to exit.

## Configuration

Type `config` and press **Return** to open `~/.config/mini/` in Finder.
Create either file as needed. Changes take effect on save.

- [config.toml](docs/spec/configuration.md) controls the shortcut, launch
  at login, search, and [app aliases and folders](docs/spec/shortcuts.md).
- [theme.toml](docs/spec/appearance.md) controls appearance.

For example, create `config.toml` to open mini with **Control-Option-K**
and use `dl` to open Downloads:

```toml
[general]
hotkey = "ctrl+opt+k"

[folders]
dl = "~/Downloads"
```

mini skips background-only helpers but includes menu bar apps. To hide
specific apps from search, use their display names:

```toml
[applications]
exclude = ["Books", "Chess"]
```

See [application filters](docs/spec/configuration.md#applications) for
the background and agent switches.

To find folders by name without giving each one a shortcut, add
[folder search patterns](docs/spec/configuration.md#folder-search).
Each `*` matches one folder level. This example adds projects under
Developer except for archive, and courses two levels under school:

```toml
[folder_search]
include = ["~/Developer/*", "~/school/*/*"]
exclude = ["~/Developer/archive", "~/school/2025"]
```

Return opens the folder in Finder. mini doesn't search files.

By default, mini [ranks matches](docs/spec/search.md#order) using your
past choices. It stores queries with their selected results on your Mac.
To turn off learning, set `learn_preferences = false` in the
[search section](docs/spec/configuration.md#search) of `config.toml`.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for project scope, bug reports
and pull requests.

## License

[MIT](LICENSE)
