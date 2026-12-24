# Explicit shortcuts

Shortcuts live in [config.toml](configuration.md#files). Both tables
start empty. Keys are search terms; the same key cannot occur twice
across the tables, ignoring case and surrounding whitespace. A key may
be the name of a built-in command or destination: the shortcut then
[ranks first](search.md#order) for that query and the built-in stays in
the results beneath it.

## Application aliases

```toml
[aliases]
term = "Ghostty"
obs = "Obsidian"
```

An alias names an [application](search.md#applications) by its full
display name. Show one result under the app's name, with its aliases
as [secondary text](appearance.md#input-and-results) even when the query
matches the name. Separate multiple aliases with commas in config order.

Omit aliases when application search is disabled or their targets are
[filtered out](configuration.md#applications). If the app is missing or
ambiguous, show an explanation only for an exact alias query. Return on
that row does nothing. Never guess between installations.

## Folders

```toml
[folders]
vault = "~/vault"
projects = "~/Developer"
```

Match only the configured key, never the path. Show the path as the
title, truncated in the middle if needed, and the key as
[secondary text](appearance.md#input-and-results). Return opens the
folder in Finder. If the target is missing or isn't a directory, report
the error instead of opening its parent.

Accept absolute paths and paths starting with `~/`. Don't expand globs
or environment variables, run commands, or open pasted paths. A shortcut
doesn't make a folder's contents, parents or siblings searchable. Only
[folder search](configuration.md#folder-search) adds folders by name.
Never suggest recent folders. The built-in [Trash](system.md#trash)
and [config](launcher.md#managing-mini) commands open only those
directories.
