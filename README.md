# mini

mini is a keyboard launcher for macOS 26. Type `sfr` to find Safari,
`disk space` to open Storage in System Settings, or `caffeine` to keep
your Mac awake.

![mini showing apps, settings and commands for “screen”](docs/mini.png)

I built mini to stay on the keyboard and keep my preferences in
dotfiles. Alongside apps and settings, mini offers a few
[system commands](docs/spec/system.md) and shortcuts to folders you
choose. It doesn't search your files or the web.

## Install

Both options build and sign mini on your Mac. You'll need Swift 6.2
or later and the macOS 26 SDK or newer, available with Xcode 26 or later.

### Homebrew

Homebrew builds the latest release from source. Run `mini` to open
the launcher:

```sh
brew install kaiole/tap/mini
mini
```

To upgrade, quit mini, run `brew upgrade kaiole/tap/mini`, then run
`mini` again. To uninstall, run `brew uninstall kaiole/tap/mini`.
Your configuration files stay in place.

### Build and open

Clone this repository and run these commands from its root:

```sh
./build-app
open build/mini.app
```

## First launch

mini opens with an empty search field, even if Spotlight already
uses mini's default shortcut, **Command-Space**.

Type `disk space` and press Return when **Storage** is selected.
System Settings should open to Storage. Use the arrow keys to choose
another result or Escape to dismiss the launcher.

There's no Dock or menu bar icon. If the shortcut doesn't work, run
`mini` or reopen `mini.app` to bring the panel back. To exit, type
`quit mini` and press Return.

## Choose a shortcut

To use Command-Space for mini, turn off Spotlight's shortcut in
**System Settings → Keyboard → Keyboard Shortcuts → Spotlight**.
mini never changes it for you.

To keep Spotlight on Command-Space, type `config` in mini and press
Return. Finder opens `~/.config/mini/`. Create `config.toml` there
with an unused shortcut. For example:

```toml
[general]
hotkey = "ctrl+opt+k"

[folders]
dl = "~/Downloads"
```

Save the file, then press **Control-Option-K**, type `dl` and press
Return to open Downloads in Finder. No restart needed.

Both `config.toml` and `theme.toml` are optional. See
[configuration](docs/spec/configuration.md#general) for defaults and
launch at login, [shortcuts](docs/spec/shortcuts.md) for app aliases
and folders, and [appearance](docs/spec/appearance.md) for the theme.

## Contributing

[Bug reports](CONTRIBUTING.md#reporting-a-bug) and
[pull requests](CONTRIBUTING.md#making-a-change) are welcome.
For a new feature, please [discuss it in a GitHub issue](CONTRIBUTING.md#proposing-a-feature)
before writing code.

## License

[MIT](LICENSE)
