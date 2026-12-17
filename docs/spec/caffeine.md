# Caffeine

## Sessions

Keep the Mac awake by preventing idle system sleep. Do not keep the
display lit, defeat screen locking, or block explicit sleep. No session
is active on startup.

| Input | Result when selected |
|---|---|
| `caffeine` while off | Start a session. |
| `caffeine` while on | Stop the session. |

A session lasts until it is stopped. There are no timed sessions, and
`caffeine` takes no duration. The result must say what Return will do,
which is also how the user sees whether a session is active. No
separate status icon: a session left on stays on, unseen, until it is
stopped or mini exits.

## Cleanup

Stopping, disabling the feature, or exiting mini releases its sleep
prevention. A crash must not leave it running. If activation fails, do
not display an active session.
