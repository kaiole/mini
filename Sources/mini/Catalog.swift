import AppKit
import MiniCore

enum Icon: Equatable, Sendable {
    case file(String)
    case symbol(String)
}

enum Action: Equatable, Sendable {
    case openApplication(String)
    case openSettings(URL)
    case openFolder(String)
    case sleep
    case displaySleep
    case lock
    case power(PowerCommand)
    case toggleCaffeine
    case openTrash
    case openConfig
    case quit
    case nothing
}

struct Entry: Sendable {
    let id: String
    let title: String
    let category: String
    let location: String?
    let alwaysShowsLocation: Bool
    let icon: Icon
    let action: Action

    init(id: String, title: String, category: String, location: String? = nil, alwaysShowsLocation: Bool = false,
         icon: Icon, action: Action) {
        self.id = id
        self.title = title
        self.category = category
        self.location = location
        self.alwaysShowsLocation = alwaysShowsLocation
        self.icon = icon
        self.action = action
    }
}

/// Every result search can offer, as the configuration enables them.
struct Catalog {
    private(set) var entries: [Entry] = []
    private(set) var items: [SearchItem] = []

    init() {}

    init(applications: [AppRecord], config: Config, caffeineOn: Bool) {
        let features = config.features
        if features.applications { addApplications(applications, aliases: config.aliases) }
        if features.systemSettings {
            for pane in SettingsPane.available {
                add(Entry(id: "settings:" + pane.bundleID, title: pane.title, category: "System Settings",
                          icon: .file(SettingsPane.app), action: .openSettings(pane.url)),
                    names: [pane.title] + pane.terms)
            }
        }
        if features.powerCommands {
            if SystemCommands.canRunPmset {
                add(command("sleep", "Sleep", symbol: "moon", .sleep), names: ["Sleep"])
                add(command("display-sleep", "Display Sleep", symbol: "display", .displaySleep), names: ["Display Sleep"])
            }
            if SystemCommands.lockScreen != nil {
                add(command("lock", "Lock Screen", symbol: "lock", .lock), names: ["Lock Screen", "lock"])
            }
            add(command("restart", "Restart", symbol: "restart", .power(.restart)), names: ["Restart"])
            add(command("shutdown", "Shut Down", symbol: "power", .power(.shutDown)), names: ["Shut Down", "shutdown"])
            add(command("logout", "Log Out", symbol: "rectangle.portrait.and.arrow.right", .power(.logOut)),
                names: ["Log Out", "logout"])
        }
        if features.caffeine {
            let title = caffeineOn ? "Stop Caffeine" : "Start Caffeine"
            add(Entry(id: "command:caffeine", title: title, category: "Caffeine",
                      icon: .symbol(caffeineOn ? "cup.and.saucer.fill" : "cup.and.saucer"), action: .toggleCaffeine),
                names: [title, "caffeine"])
        }
        if features.trash {
            add(command("trash", "Trash", symbol: "trash", .openTrash), names: ["Trash"])
        }
        add(Entry(id: "command:config", title: "mini Configuration", category: "mini",
                  location: Paths.abbreviated(Paths.configDirectory), icon: .symbol("gearshape"), action: .openConfig),
            names: ["mini Configuration", "config"])
        add(Entry(id: "command:quit", title: "Quit mini", category: "mini", icon: .symbol("xmark.circle"), action: .quit),
            names: ["Quit mini"])
        for folder in config.folders {
            add(Entry(id: "folder:" + folder.normalizedKey, title: folder.key, category: "Folder", location: folder.target,
                      alwaysShowsLocation: true, icon: .file(Paths.expanded(folder.target)),
                      action: .openFolder(folder.target)),
                names: [], shortcuts: [folder.normalizedKey])
        }
    }

    private mutating func addApplications(_ applications: [AppRecord], aliases: [Shortcut]) {
        var byName: [String: [AppRecord]] = [:]
        for app in applications { byName[app.name.lowercased(), default: []].append(app) }
        var aliasKeys: [String: [String]] = [:]
        for alias in aliases {
            let target = alias.target.trimmingCharacters(in: .whitespaces)
            let matches = byName[target.lowercased()] ?? []
            if matches.count == 1 {
                aliasKeys[matches[0].path, default: []].append(alias.normalizedKey)
                continue
            }
            let title = matches.isEmpty
                ? "\(alias.key): no application is named \(target)"
                : "\(alias.key): \(matches.count) applications are named \(target)"
            add(Entry(id: "alias:" + alias.normalizedKey, title: title, category: "Alias",
                      icon: .symbol("exclamationmark.triangle"), action: .nothing),
                names: [], shortcuts: [alias.normalizedKey], exactShortcutOnly: true)
        }
        for app in applications {
            let folder = URL(fileURLWithPath: app.path).deletingLastPathComponent().path
            add(Entry(id: "app:" + app.path, title: app.name, category: "Application", location: Paths.abbreviated(folder),
                      icon: .file(app.path), action: .openApplication(app.path)),
                names: [app.name], shortcuts: aliasKeys[app.path] ?? [])
        }
    }

    private func command(_ id: String, _ title: String, symbol: String, _ action: Action) -> Entry {
        Entry(id: "command:" + id, title: title, category: "System", icon: .symbol(symbol), action: action)
    }

    private mutating func add(_ entry: Entry, names: [String], shortcuts: [String] = [], exactShortcutOnly: Bool = false) {
        entries.append(entry)
        items.append(SearchItem(id: entry.id, title: entry.title, names: names, shortcuts: shortcuts,
                                exactShortcutOnly: exactShortcutOnly))
    }
}

struct SettingsPane: Sendable {
    let title: String
    let terms: [String]
    /// The settings extension in /System/Library/ExtensionKit/Extensions that draws the pane.
    let extensionName: String
    let bundleID: String

    var url: URL { URL(string: "x-apple.systempreferences:" + bundleID)! }

    static let app = "/System/Applications/System Settings.app"

    static let all = [
        SettingsPane(title: "Storage", terms: ["storage"], extensionName: "Storage", bundleID: "com.apple.settings.Storage"),
        SettingsPane(title: "Software Update", terms: ["software update"], extensionName: "SoftwareUpdateSettingsExtension",
                     bundleID: "com.apple.Software-Update-Settings.extension"),
        SettingsPane(title: "Login Items & Extensions", terms: ["login items"], extensionName: "LoginItems",
                     bundleID: "com.apple.LoginItems-Settings.extension"),
        SettingsPane(title: "Wi-Fi", terms: ["wifi", "wi-fi"], extensionName: "Wi-Fi", bundleID: "com.apple.wifi-settings-extension"),
        SettingsPane(title: "Bluetooth", terms: ["bluetooth"], extensionName: "Bluetooth", bundleID: "com.apple.BluetoothSettings"),
        SettingsPane(title: "Displays", terms: ["displays"], extensionName: "DisplaysExt",
                     bundleID: "com.apple.Displays-Settings.extension"),
        SettingsPane(title: "Sound", terms: ["sound"], extensionName: "Sound", bundleID: "com.apple.Sound-Settings.extension"),
        SettingsPane(title: "Keyboard", terms: ["keyboard"], extensionName: "KeyboardSettings",
                     bundleID: "com.apple.Keyboard-Settings.extension"),
        SettingsPane(title: "Privacy & Security", terms: ["privacy"], extensionName: "SecurityPrivacyExtension",
                     bundleID: "com.apple.settings.PrivacySecurity.extension"),
    ]

    /// The panes whose extension this Mac has.
    static let available = all.filter {
        Bundle(path: "/System/Library/ExtensionKit/Extensions/\($0.extensionName).appex")?.bundleIdentifier == $0.bundleID
    }
}
