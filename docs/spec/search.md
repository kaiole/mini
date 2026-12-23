# Search

## Matching

Search a single list of enabled destinations and commands, locally.
Ignore leading and trailing whitespace and letter case. An empty or
whitespace-only query has no results. Never send a query to a web search,
a shell, or a general file search.

Match names and explicitly configured shortcuts. Also match the start of
[settings synonyms](settings.md#direct-destinations). With fuzzy search on,
also match initials and letters in order, so `am` can find Activity Monitor
and `sfr` can find Safari. With it off, require a contiguous match;
initials do not count.

## Order

Rank each result by its strongest match, best first:

1. Exact [alias](shortcuts.md#application-aliases) or configured folder key.
2. Exact result name.
3. Exact settings synonym, so `sleep` finds Sleep before Lock Screen Settings.
4. Prefix of the name or shortcut.
5. Prefix of a later word of the name, so `code` finds Visual Studio
   Code.
6. Prefix of a settings synonym. Do not fuzzy-match synonyms.
7. Initials.
8. Other contiguous text.
9. Other fuzzy matches.

Show each destination only once, even when both its name and alias match.
Within a match group, order by:

1. The last successful selection for the same normalized query.
2. How often the destination has been selected successfully, most first.
3. Display name, or the configured key for a [folder](shortcuts.md#folders).
4. A stable destination identifier.

The first two are learned, and apply only while
[preference learning](configuration.md#search) is enabled. For example,
choosing Stocks over Storage for `sto` puts Stocks first for the next
`sto`; for `st` it counts only as one more selection of Stocks. Keep
what is learned across launches, in
`~/Library/Application Support/mini` and never in the
[configuration files](configuration.md#files). Deleting it resets
learning and harms nothing else. What was learned about a destination
that is missing is kept but not used, and applies again if the
destination returns.

Never learn from dismissal or failure, nor from
[restart, shutdown or logout](system.md#power-and-session). An unchanged
query and catalog must not reshuffle while the user is choosing.

## Applications

Include the applications in the system, shared, and current user's
Applications folders and in every folder beneath them, without looking
inside an application. Include hidden apps and hidden symbolic links
to apps. Also include Finder and the applications in
`/System/Library/CoreServices/Applications`. Exclude mini itself and
missing applications. There is no list of applications to hide. Reflect
installs, removals and renames without requiring a restart.

Show the app's display name. Disambiguate different apps with the same
name by location. Return opens the app or brings its existing instance
forward. Do not force another instance, quit it, or offer file actions.

## Engineering decisions

### Finder is named, its folder is not searched

Finder is in `/System/Library/CoreServices`, which on macOS 26.6.2 holds
117 applications, most of them agents and helpers the system starts
itself, such as Dock, loginwindow and WiFiAgent. Searching that folder
to reach Finder would list them all. An application wanted from there
is added by name, as Finder is.
