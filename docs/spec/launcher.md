# Launcher

## Opening and closing

The global shortcut toggles one panel on the active desktop. Center it
horizontally on the display containing the pointer, at the
[configured height](appearance.md#window) in the upper third by default.
Focus the input immediately, even over a full-screen app.

Opening mini directly shows the panel, even if mini is already running
or the shortcut doesn't work. A [login launch](configuration.md#general)
normally starts hidden.

Start with an empty field. No recent items, suggestions, onboarding,
toolbar, or footer. The panel grows downwards to fit the results without
moving the input. Keep the selected row visible as the list scrolls.

Escape, pressing the shortcut again, or switching away dismisses the
panel and clears the query. On keyboard dismissal, return focus to the
previous app. On click away, respect the user's new focus.

There is no Dock or menu bar icon.

## Choosing a result

- Typing updates [search results](search.md#matching) without a submit
  step. Select the first match whenever the query changes.
- The field edits text as any macOS text field does, input methods
  included. While an input method is composing, Return and the arrow
  keys belong to it.
- Up and Down move the selection one row, stopping at either end.
  `ctrl+P` and `ctrl+N` do the same.
- Return activates only the selected result. No match means no action.
  There are no secondary actions or modifier menus.
- On success, dismiss the panel and let the destination take focus.
  A command that opens nothing returns focus to the previous app.
  If mini cannot start the action, keep the query and show a short
  explanation in the panel's [message line](appearance.md#layout).
  Never try the next result automatically.

## Responsiveness

- The targets are a visible panel ready for input within 50 ms of every
  shortcut press and results in the same frame as the edit. These are
  performance goals, not guarantees.
- Before the panel takes focus, [early keystrokes can reach the
  previous app](#the-panel-never-activates-mini).
- While the panel is hidden, mini does no periodic work.

## Managing mini

- `config` opens the mini configuration directory in Finder, creating
  the directory if necessary. It does not generate or overwrite files.
- `quit mini` exits mini, even with application results disabled. This
  is the only quit command.

These commands are always available. See
[Configuration](configuration.md#files) for the directory and file names.

## Engineering decisions

### Nothing unbounded between a key and the screen

Disk reads and calls to other processes can stall indefinitely. To meet
the [response targets](#responsiveness), reuse the panel, keep the
catalog and learned rankings in memory, and show rows without waiting
for icons.

### The panel never activates mini

A nonactivating `NSPanel` accepts keys over full-screen apps without
deactivating the current app. This preserves focus on keyboard dismissal
and respects a click elsewhere. When a direct launch activates mini,
hiding it on keyboard dismissal or after a command that opens nothing
lets macOS restore the previous app.

Intercepting keys before the panel takes focus would require an event
tap and a permission mini [doesn't request at launch](README.md#platform).

### One mini at a time

Checking the running app list risks two simultaneous launches each
seeing the other and both exiting. Instead, mini claims a named local
`CFMessagePort`. A second instance asks the owner to show its panel
and exits. A second instance [started at login](configuration.md#a-login-launch-says-so)
exits without requesting the panel.

On macOS 26.6.2 a second process couldn't claim an existing name.
Apple doesn't document the reason port creation fails. If mini can't
find a remote port by that name, it continues without a port.
