# Engineering decisions

## Language and frameworks

Swift can call the AppKit, Carbon and Service Management APIs mini
needs directly. The panel, [global shortcut](../spec/configuration.md#what-mini-can-know-about-its-shortcut)
and [login item](../spec/configuration.md#a-login-launch-says-so)
don't require a separate Objective-C wrapper.
