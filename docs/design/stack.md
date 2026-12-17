# Language and frameworks

mini is written in Swift on AppKit.

What the spec asks of macOS is reached through interfaces Apple
publishes for C, Objective-C and Swift: the global shortcut, a panel
that takes keys with no Dock icon, opening applications and settings
panes, the login item, holding off idle sleep. Swift calls them
directly. The Carbon call that registers the shortcut was run from Swift
on macOS 26.6.2 while settling
[what mini can know about its shortcut](../spec/configuration.md#what-mini-can-know-about-its-shortcut).

C++ was the alternative considered. It reaches the Objective-C
interfaces only through an Objective-C++ layer around each, and a
catalog of a few hundred entries leaves it nothing to win on speed: the
[bounds](../spec/launcher.md#responsiveness) are set by showing a
window and loading icons, not by matching. That last point is inferred
from the catalog's size, not measured.
