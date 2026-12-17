# System commands

## Power and session

| Command | Effect |
|---|---|
| `sleep` | Put the Mac to sleep. |
| `display sleep` | Turn off the displays without putting the Mac to sleep. |
| `lock` | Lock the current session. |
| `restart` | Restart the Mac. |
| `shutdown` | Shut down the Mac. |
| `logout` | Log out of the current account. |

For restart, shutdown and logout, require explicit confirmation naming
the action. Use the macOS confirmation if available; do not ask twice.
Selecting a result and holding Return must not confirm it. Escape cancels.
Respect application save prompts and cancellation. Never force termination.
mini [learns nothing](search.md#order) from these three commands.

Sleep, display sleep and lock act immediately. `lock` is offered only
where [macOS gives mini a way](README.md#platform) to lock the session.
For preventing idle sleep instead, see [Caffeine](caffeine.md#sessions).

## Trash

`trash` opens the user's Trash in Finder. There is no command to empty
Trash, delete items or search its contents.

## Engineering decisions

### macOS owns the confirmation

macOS shows the confirmation for restart, shutdown and logout, so mini
controls neither the dialog's keys nor its outcome. Two things follow.

mini sends the request when Return is released, not when it is pressed.
The dialog's default button is the action itself, and a Return still
held when the dialog appears could press it. That a held key does so is
inferred, not tested.

mini learns nothing from these commands, because it is not told whether
the dialog was accepted or cancelled. That too is inferred, not tested.

What must hold: no key event of the selection reaches the dialog, and
nothing is learned from an outcome mini cannot see.
