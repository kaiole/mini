# Configuration

## Files

All user preferences live in two optional UTF-8 TOML files:

- `~/.config/mini/config.toml` controls behavior and
  [explicit shortcuts](shortcuts.md#explicit-shortcuts).
- `~/.config/mini/theme.toml` controls [appearance](appearance.md#appearance).

No preferences GUI or setup wizard. Run with defaults if both files
are absent. Never rewrite the user's files or store learned rankings
in them. The examples below show defaults unless marked otherwise.

## General

```toml
[general]
hotkey = "cmd+space"
launch_at_login = false
max_results = 6
```

- The shortcut is one key with one or more of `cmd`, `opt`, `ctrl`, or
  `shift`. Never change Spotlight's or another app's bindings. The
  default is the shortcut Spotlight ships with, so the user turns
  Spotlight's off in System Settings. When Spotlight still holds the
  shortcut, or macOS refuses it, keep the previous working shortcut.
  At launch there is none: open the panel with instructions to turn
  Spotlight's off or change mini's.
- Launch at login starts mini hidden, unless the launch has those
  instructions or a [diagnostic](#editing-and-recovery) to show.
  Respect macOS approval and report if the requested login behavior
  cannot be enabled.
- `max_results` is the positive number of rows visible before scrolling,
  not a cap on [matches](search.md#matching).

## Search

```toml
[search]
fuzzy = true
learn_preferences = true
```

These switches control [matching](search.md#matching) and
[ranking](search.md#order). With learning off, neither use nor update
learned preferences.

## Features

```toml
[features]
applications = true
system_settings = true
power_commands = true
caffeine = true
trash = true
```

A disabled feature contributes no results. Power commands cover only
[power and session actions](system.md#power-and-session). The remaining
switches are independent. To remove all personal folder shortcuts,
omit the [folders table](shortcuts.md#folders).

## Editing and recovery

Apply saves without restarting mini, including when an editor replaces
a file or the file is a symlink into a dotfiles repository. Update a
visible panel in place without clearing its query. Do not activate any
result as a side effect of a reload.

Validate each file as a whole. Missing keys use defaults, not stale
values. Removing a file restores its defaults. Syntax errors, unknown
keys outside user-defined tables, wrong types and invalid values reject
the affected file. Keep the configuration last accepted from it since
mini started. A file rejected at launch gives its defaults, and mini
opens the panel at once to show the diagnostic. Login Items are the
exception: they stay as macOS has them until mini accepts a
`config.toml` or finds none. A broken theme cannot prevent a valid
shortcut change.

Show a concise diagnostic in the panel's
[message line](appearance.md#layout) on the current or next invocation,
naming the file and offending key or line where possible. Clear it on a
successful reload. A bad edit must never leave the launcher inaccessible.

## Engineering decisions

### What mini can know about its shortcut

macOS does not tell an app that its shortcut is already taken.
On macOS 26.6.2, registering `cmd+space` reported success while
another launcher was running with the same shortcut; macOS refused
only a second registration by the same process.
So "another app owns it" is not a state mini can act on, and no rule
depends on it.

Spotlight is the exception. Whether its shortcut is on, and on which
keys, is in the user's preferences: entry 64 of `AppleSymbolicHotKeys`
in `com.apple.symbolichotkeys`, read on macOS 26.6.2. Apple does not
document the entry. mini reads it and never writes it.

### No copy of the last good configuration

A file rejected at launch falls back to defaults, not to what mini
accepted in an earlier run. Keeping that would need a copy outside the
user's files, and mini would then follow settings that are in no file
the user can read or keep in a dotfiles repository. Opening the panel
with the diagnostic is what keeps a bad edit from locking the user out.

`launch_at_login` is not applied from those defaults. Its default
would take mini out of Login Items, a change to the Mac that outlasts
the bad edit: correcting the file puts mini back only while mini is
running to read it. What must hold: a rejected file changes nothing
outside mini.

### A login launch says so

A launch at login starts hidden and a direct launch opens the panel, so
mini must tell the two apart. The login item is a launch agent inside
mini.app, `Contents/Library/LaunchAgents/com.kaiole.mini.login.plist`,
registered with `SMAppService.agent`, and its arguments include
`--login`. Registering mini.app itself with `SMAppService.mainApp` is
the simpler call, but whether macOS then says that a launch came from
login is not known; it was not tested.

Registering the agent also starts it at once: `RunAtLoad` is what
starts it at login, and SMAppService's header says a registered agent
"is immediately bootstrapped and may begin running". This was read, not
observed. That second mini is a login launch, so it
[exits without asking for the panel](launcher.md#one-mini-at-a-time),
and turning the setting on does not open the panel over the editor.

What must hold: a launch from the login item can be told from every
other launch without asking macOS anything at startup.
