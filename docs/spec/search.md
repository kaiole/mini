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
3. Exact settings synonym. For `sleep`, Lock Screen Settings ranks
   after Sleep but before Display Sleep.
4. Prefix of the name or shortcut.
5. Prefix of a later word of the name, so `code` finds Visual Studio
   Code.
6. Prefix of a settings synonym. Do not fuzzy-match synonyms.
7. Initials.
8. Other contiguous text.
9. Other fuzzy matches.

Show each destination only once, even when both its name and alias match.
Each [folder key](shortcuts.md#folders) is a distinct result, even when
several keys or a discovered folder open the same path. Within a match
group, order by:

1. The last successful selection for the same normalized query.
2. How often the destination has been selected successfully, most first.
3. Display name, or the configured key for a [folder](shortcuts.md#folders).
4. A stable destination identifier.

The first two criteria apply only with
[preference learning](configuration.md#search) enabled. Choosing Stocks
over Storage for `sto` puts Stocks first for the next `sto`. For `st`,
it counts only as one more selection.

Store selections in `~/Library/Application Support/mini/learned.json`,
never in [configuration files](configuration.md#files). Deleting the
file resets learning. Keep preferences for missing destinations and
use them again if the destinations return.

Never learn from dismissal, failure or
[restart, shutdown or logout](system.md#power-and-session). Keep results
stable while the user is choosing with an unchanged query and catalog.

## Applications

Search `/System/Applications`, `/Applications`, `~/Applications` and
`/System/Library/CoreServices/Applications` recursively. Include hidden
apps, hidden links to apps and Finder. Don't descend into packages or
follow directory symlinks when scanning. Exclude mini itself, missing
apps and duplicate paths to the same app. Reflect installs, removals
and renames without a restart.

Apply the [application filters](configuration.md#applications) to the
installed apps before matching names or [aliases](shortcuts.md#application-aliases).

Show the app's display name. Disambiguate different apps with the same
name by location. Return opens the app or brings its existing instance
forward. Do not force another instance, quit it, or offer file actions.

## Discovered folders

Offer each directory matched by [folder search](configuration.md#folder-search)
once, even for overlapping patterns. Never offer files, enter packages
or follow directory symlinks. Skip hidden descendants during expansion.
A literal root can name a hidden directory. Skip missing paths. Report
a permission denial as an [action error](launcher.md#choosing-a-result)
without dropping matches elsewhere.

Match just the folder name alongside other results. Show the parent path
as [secondary text](appearance.md#input-and-results), even for unique
names. Before opening a cached result in Finder, verify the selected
path still qualifies, including its ancestors. If not, report an
[action error](launcher.md#choosing-a-result). A delayed scan error
must not replace an activation error.

Refresh on opening the panel and after pattern edits. Keep searching
the last completed scan while refreshing. If the panel opens at launch,
wait for the first search before scanning.

## Engineering decisions

### Folder discovery starts with use

Reading a directory such as Downloads can prompt for permission.
Defer discovery to respect the [launch permission rule](README.md#platform).
Scan off the main thread and reuse results across edits, so neither
opening the panel nor [typing](launcher.md#nothing-unbounded-between-a-key-and-the-screen)
waits on a directory listing.

### Finder is named, its folder is not searched

Scanning all of `/System/Library/CoreServices` for Finder would also
list system helpers such as Dock, loginwindow and WiFiAgent. Add apps
from that directory by name instead.
