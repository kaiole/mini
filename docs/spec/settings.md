# System Settings

## Direct destinations

Return on a settings result opens System Settings at the named
destination, including when System Settings is already open elsewhere.
A match for a pane is distinct from launching the System Settings app.

The first release must cover these destinations where available:

| Search term | Destination |
|---|---|
| `storage` | General → Storage |
| `software update` | General → Software Update |
| `login items` | General → Login Items & Extensions |
| `wifi` or `wi-fi` | Wi-Fi |
| `bluetooth` | Bluetooth |
| `displays` | Displays |
| `sound` | Sound |
| `keyboard` | Keyboard |
| `privacy` | Privacy & Security |

Use the destination's name as the result title. A search term in the
table matches and ranks [as the name does](search.md#order). Alternate
terms for one destination must not produce duplicate rows. Do not offer individual
preference values or change settings on the user's behalf.

## Availability

Only offer destinations supported on the current Mac. Opening the
top-level window or General alone does not count as opening Storage.
Verify the actual pane on [the supported macOS release](README.md#platform),
not just that macOS accepted the request. Hide known broken destinations and report
detectable opening failures as [action errors](launcher.md#choosing-a-result).
