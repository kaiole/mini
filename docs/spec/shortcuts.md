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

If the app is absent, ambiguous, or application search is disabled, the
alias cannot launch it. Never guess between two installations. An
alias whose app is absent or ambiguous gives one row, only for a query
that is exactly its key, saying which of the two it is; Return on that
row does nothing.

## Folders

```toml
[folders]
vault = "~/vault"
projects = "~/Developer"
```

Only a listed key makes a personal folder searchable. Match the key,
not the path. Use the configured path as the title, truncating it in the
middle if needed. Show the key as [secondary text](appearance.md#input-and-results).
Return opens that directory in Finder. Accept absolute paths and paths starting with
`~/`. No globbing, environment substitution, or command execution.

Listing `vault` does not make its children, parents, or siblings searchable.
Never offer recent folders, enumerate directory contents for search,
or treat pasted paths as instructions to open them. If the target is
missing or not a directory, report that rather than opening its parent.

The built-in [Trash](system.md#trash) and
[config](launcher.md#managing-mini) commands are specific destinations,
not permission to search the filesystem.
