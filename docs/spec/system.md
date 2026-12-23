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

For restart, shutdown and logout, require one explicit confirmation
naming the action. Use the system prompt only if it requires an answer.
In mini, press and release Return again to confirm. Holding Return
must not confirm. Escape cancels; other keys cancel and pass through
to the field.

Respect save prompts and cancellation. Never force termination.
mini [learns nothing](search.md#order) from these three commands.

Sleep, display sleep and lock act immediately. `lock` is offered only
where [macOS gives mini a way](README.md#platform) to lock the session.
For preventing idle sleep instead, see [Caffeine](caffeine.md#sessions).

## Trash

`trash` opens the user's Trash in Finder. There is no command to empty
Trash, delete items or search its contents.

## Engineering decisions

### mini asks, macOS acts

The macOS confirmation can proceed on a timeout. To require a deliberate
choice, mini asks for confirmation itself. Waiting for Return to be
released keeps the key event from reaching the next window.

After confirmation, mini sends loginwindow `kAERestart`, `kAEShutDown`
or `kAEReallyLogOut`. Apple describes these requests as skipping the
system countdown while letting apps handle unsaved work. macOS can
prompt for Automation access to loginwindow. A refusal is an
[action error](launcher.md#choosing-a-result).

mini can't tell if an app cancelled the request, so the selection
doesn't affect ranking.
