# System Settings

## Direct destinations

Return on a settings result opens System Settings at the named
destination, including when System Settings is already open elsewhere.
A pane is distinct from the System Settings app. Do not offer individual
preference values or change settings on the user's behalf.

Include these pages where available:

- General, About, Software Update, Storage, AppleCare & Warranty,
  AirDrop & Continuity, Login Items & Extensions, Language & Region,
  Date & Time, Sharing, Time Machine, Device Management, Startup Disk,
  Transfer or Reset.
- Apple Account, Internet Accounts, Users & Groups, Wallet & Apple Pay,
  Game Center.
- Wi-Fi, Bluetooth, Network, Battery or Energy Saver.
- Appearance, Menu Bar, Desktop & Dock, Displays, Wallpaper, Spotlight,
  Apple Intelligence & Siri or Siri.
- Notifications, Sound, Focus, Screen Time, Lock Screen, Touch ID &
  Password or Login Password.
- Keyboard, Keyboard Shortcuts, Trackpad, Mouse, Printers & Scanners.
- Accessibility, VoiceOver, Zoom, Voice Control, Motion, Pointer Control,
  Captions, Personal Voice (Apple silicon only).
- Privacy & Security, Location Services, Camera, Microphone, Bluetooth
  permissions, Accessibility permissions, Input Monitoring, Full Disk
  Access, Files & Folders, Screen & System Audio Recording, Automation,
  Developer Tools, App Management, Remote Desktop, FileVault and
  Background Security Improvements.

Use the page name, qualifying ambiguous titles: for example, Lock Screen
Settings opens a pane while [Lock Screen](system.md#power-and-session)
locks the Mac. Distinguish Accessibility Permissions from Accessibility.

Match `wifi`, `login items` and `privacy` as names. Also match common
[synonyms](search.md#order), including `charging` for Battery, `disk space`
for Storage, `dark mode` for Appearance, `brightness` and `resolution` for
Displays, `volume` for Sound, `startup apps` for Login Items & Extensions,
`backup` for Time Machine, `fingerprint` for Touch ID, `sleep` for Lock
Screen Settings and `screen recording` for Screen & System Audio Recording.
Show only one result per destination.

When [icons are shown](appearance.md#input-and-results), use the page's
native icon in its original colors. Fall back to the parent pane's icon,
then the System Settings app icon.

## Availability

Offer only destinations supported on this Mac. Match the power and login
pages to the hardware. Omit the login page for guests. Reflect changes
to Touch ID, mouse and trackpad availability without restarting mini.

Opening the top-level window or General alone does not count as opening
Storage. Verify the actual page on [the supported macOS release](README.md#platform),
not just that macOS accepted the request. Hide known broken destinations
and report detectable opening failures as [action errors](launcher.md#choosing-a-result).

## Engineering decisions

### A destination is a verified route, not just an installed extension

The `x-apple.systempreferences:` URL uses the settings extension's bundle
identifier and, for some pages, a query naming the page within it.
General belongs to System Settings itself. Check the installed bundle
identifier and keep the query in the identity used for learning: Full
Disk Access and Privacy & Security share a bundle but not a destination.

These routes are undocumented. An installed extension or search term
doesn't prove a page opens. On macOS 26.6.2, the Firewall route opened
only Network and the Mouse route did nothing without a mouse.

### Detect pointing devices without opening them

Check the advertised `DeviceUsagePairs` when devices appear or disappear.
Leave the devices inactive. On macOS 26.6.2, `IOHIDDeviceConformsTo`
triggered an Input Monitoring prompt, violating the
[launch permission rule](README.md#platform). Reading usage pairs did not.

### Icons come from this Mac

Resolve artwork through macOS [off the typing path](launcher.md#nothing-unbounded-between-a-key-and-the-screen).
A pane's file icon isn't always its settings icon. For example, use
the appropriate graphic type identifier for Battery or Energy Saver,
and the App Store icon for App Management.

`NSWorkspace` can return a drawable placeholder on failure. Compare
rendered pixels with the Mac's generic icons before accepting a result.
Track parent panes explicitly for fallback: Storage has its own
extension but belongs to General.
