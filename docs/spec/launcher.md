# Launcher

## Opening and closing

While mini is running, its global shortcut toggles a single panel on the
active desktop. Open it horizontally centered in the upper third of the
display containing the pointer. Focus the input immediately, including
when another app is in full screen. Opening mini directly while it is
already running shows the same panel, even without a working shortcut.
Starting mini directly opens the panel too; only a
[launch at login](configuration.md#general) starts hidden.

Start with an empty field. No recent items, suggestions, onboarding,
toolbar, or footer. The panel grows downwards to fit the results without
moving the input. Keep the selected row visible as the list scrolls.

Escape, pressing the shortcut again, or switching away dismisses the
panel and clears the query. On keyboard dismissal, return focus to the
previous app. On click away, respect the user's new focus.

There is no Dock or menu bar icon. For the shortcut and startup behavior
see [Configuration](configuration.md#general).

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
  explanation in the panel's [message line](appearance.md#layout). Never try the next result automatically.

## Responsiveness

- The panel is visible and accepts typing within 50 ms of the shortcut.
  The bound is for the slowest opening, not the average.
- A key pressed after the shortcut is never lost, including one pressed
  before the panel is visible.
- Results update in the same frame as the character that changed the
  query.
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

The bounds in [Responsiveness](#responsiveness) are worst cases, so the
work between the shortcut or a keystroke and the next frame needs a
bound of its own. Reading a disk and waiting on another process have
none. So the panel is built once at startup and then only shown and
hidden, the catalog and the learned order are held in memory, and an
icon that is not loaded yet never holds up its row. A design that reads
or asks on that path can meet the bounds on average and still break
them.

This is inferred from the bounds, not measured.

### The panel never activates mini

The panel is an `NSPanel` with the `nonactivatingPanel` style: it takes
the keys while the app the user was in stays active. That is what keeps
focus over a full-screen app, and what lets a keyboard dismissal leave
focus where it was and a click away keep the user's new focus, with no
record of the previous app. Activating mini to show the panel would make
each of those mini's job, and the previous app's windows would lose
their active state while the panel is up.

When mini is started directly, macOS activates it anyway. A keyboard
dismissal, or a command that opens nothing, then hides mini, and macOS
returns focus to the app before it.

A key pressed after the shortcut but before the panel takes the keys
goes to the app that had them. Holding it back would need an event tap,
which needs a permission the [platform rules](README.md#platform) do not
let mini ask for at launch. The gap is one pass of the main thread, and
it is not measured.

### One mini at a time

mini claims a name from macOS when it starts, as a local
`CFMessagePort`. A second mini is refused the name, asks the first
through that port to show its panel, and exits. macOS gives the name to
one process at a time and takes it back when that process exits, so of
two minis that start together exactly one goes on running.

Looking for another mini among the running applications is the simpler
check, and it fails for that pair: each sees the other and both exit.
No such start was seen. A login where macOS reopens mini from the last
session while the
[login item](configuration.md#a-login-launch-says-so) starts it is
where one could happen. A login launch that finds mini running exits
without asking for the panel.

That a second process is refused a name already held was seen on macOS
26.6.2. Apple documents only that creating the port can fail.
