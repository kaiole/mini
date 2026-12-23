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

These routes are undocumented. On macOS 26.6.2 the Network extension
lists a Firewall search term, but its URL with that query opened only
Network. The Mouse extension was installed even when its URL did nothing
without a mouse. Neither enumerating search terms nor checking installed
bundles alone establishes which pages can be opened.

### Detect pointing devices without opening them

To keep [launch permission-free](README.md#platform), mini watches device
arrivals and removals and reads the usage pairs each device advertises.
The manager leaves the devices themselves inactive. On macOS 26.6.2,
even with independent devices, calling `IOHIDDeviceConformsTo` to tell a
trackpad from a mouse triggered an Input Monitoring request. Reading
`DeviceUsagePairs` did not.

### Icons come from this Mac

Most extensions have the pane icon as their file icon. Some pages
instead have a graphic type identifier, including the two different
power icons. On macOS 26.6.2 the power extension's file icon was a generic
plug-in, and Privacy & Security specified the App Store app's icon for
App Management. Resolve these icons through macOS, not by copying artwork
into mini, and keep icon lookup [off the typing path](launcher.md#nothing-unbounded-between-a-key-and-the-screen).

`NSWorkspace` returns a drawable placeholder when an icon lookup fails.
Compare the rendered pixels with this Mac's generic icons before accepting
an image, or a placeholder can prevent the fallback to the pane or app.
The route alone does not identify the parent pane: Storage has its own
extension but belongs to General.
