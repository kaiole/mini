import AppKit

let app = NSApplication.shared
let delegate = AppDelegate(launchedAtLogin: CommandLine.arguments.contains("--login"))
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
