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

### mini asks, macOS acts

The confirmation macOS shows for restart, shutdown and logout goes
ahead on its own: loginwindow's text on macOS 26.6.2 reads "If you do
nothing, the computer will restart automatically in %@", and the same
for shutting down and logging out. An action taken when nobody answers
is not explicit confirmation, so that dialog is not one mini can use,
and mini asks itself, in the panel's message line.

Return confirms when it is released after a press that began once the
question was shown. The Return that chose the result, and its repeats,
never confirm, and no key of the confirmation is left to reach a window
that opens next. Escape, or any other key, cancels.

mini then sends loginwindow the request that skips its dialog and asks
each app to quit (`kAERestart`, `kAEShutDown`, `kAEReallyLogOut`), so
save prompts and cancelling stay with the apps and nothing is forced.
That these requests ask the apps rather than force them is Apple's
description of them; it was not tested.

Sending them needs the user's Automation consent for loginwindow: on
macOS 26.6.2, `AEDeterminePermissionToAutomateTarget` answers
`errAEEventWouldRequireUserConsent` for all three to a process not yet
allowed. So the first request mini sends shows macOS's consent prompt,
and a refusal reaches the panel as an action error.

mini learns nothing from these commands, because it is not told whether
an app cancelled the request.

What must hold: the action follows only a deliberate Return given after
the question, and nothing is learned from an outcome mini cannot see.
