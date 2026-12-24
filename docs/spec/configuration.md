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

- `hotkey` combines one key with one or more of `cmd`, `opt`, `ctrl` and
  `shift`. Never change another app's bindings. If Spotlight uses the
  shortcut or macOS refuses it, keep the previous working shortcut and
  show instructions. At launch there's no previous shortcut, so open
  the panel with instructions.
- `launch_at_login` starts mini hidden unless it needs to show shortcut
  instructions or a [configuration error](#editing-and-recovery).
  Respect macOS approval and report problems with Login Items.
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

## Applications

```toml
[applications]
include_background = false
include_agents = true
exclude = []
```

- `include_background` includes background-only apps (`LSBackgroundOnly`),
  such as helpers for opening links.
- `include_agents` includes agent apps (`LSUIElement`), such as menu bar
  utilities. If an app sets both flags, both switches must be on.
- `exclude` always wins. Use full display names as shown in mini, for
  example `["Books", "Chess"]`. Ignore case and surrounding whitespace.
  Hide every installation with that name, not partial matches or other
  types of result.

## Folder search

```toml
[folder_search]
include = []
exclude = []
```

Add [folders to search](search.md#discovered-folders) by path. With no
includes, mini scans no folders for this feature. For example:

```toml
[folder_search]
include = ["~/personal/*", "~/school/*/*", "~/work/*/projects/*", "~/vault"]
exclude = ["~/personal/archive", "~/school/2025", "~/work/*/projects/old"]
```

- Both lists take absolute paths or paths starting with `~/`.
  A whole path component `*` matches exactly one directory level.
  `~/school/*/*` adds courses, not the school or year folders.
  A literal path adds only that folder. Don't use `.`, `..`, partial
  wildcards or recursive `**`. No other characters have special meaning.
- Exclude a path and its whole subtree, regardless of case or pattern
  order. Exclusions affect only discovery, never [folder keys](shortcuts.md#folders).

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

Apply saves without restarting, including file replacements and edits
through symlinks. Preserve the query and, if still available, the
selected result. Never activate a result on reload.

Validate each file independently as a whole. Missing keys and deleted
files revert to defaults. Reject unreadable files, syntax errors,
unknown settings, wrong types and invalid values.

- On reload, keep the last valid settings for the rejected file.
- At launch, use defaults for that file and open the panel to show the
  error. If `config.toml` is invalid, leave Login Items unchanged until
  the file is valid or removed.

Show the error in the [message line](appearance.md#layout) now or when
the panel next opens. Name the file and, where possible, the key or
line. Clear the error after a successful reload. A bad edit must never
leave the launcher inaccessible.

## Engineering decisions

### What mini can know about its shortcut

Successful registration doesn't rule out a conflict. On macOS 26.6.2,
`cmd+space` registered even while another launcher used it. For Spotlight,
mini reads but never writes the undocumented entry 64 of
`AppleSymbolicHotKeys` in `com.apple.symbolichotkeys`. If the entry is
missing, mini assumes Spotlight uses its default shortcut.

### No copy of the last good configuration

Persisting a fallback across launches would let settings absent from
the user's files control mini. Use defaults instead, except for
`launch_at_login`: applying its default could remove mini from Login
Items and prevent it from starting to read a corrected file.

### A login launch says so

The bundled launch agent `com.kaiole.mini.login.plist` passes `--login`
so mini can distinguish a login launch from a direct launch without
querying macOS at startup. Registering the agent with `SMAppService`
may start it immediately. The [second instance](launcher.md#one-mini-at-a-time)
must exit without opening the panel over the user's editor.
