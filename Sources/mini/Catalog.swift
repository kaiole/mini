import AppKit
import MiniCore

enum Icon: Hashable, Sendable {
    case file(String)
    case settings([SettingsPane.IconSource])
    case symbol(String)
}

enum Action: Equatable, Sendable {
    case openApplication(String)
    case openSettings(URL)
    case openFolder(String)
    case openDiscoveredFolder(String)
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
    let shortcutLabel: String?
    let icon: Icon
    let action: Action

    init(id: String, title: String, category: String, location: String? = nil, shortcutLabel: String? = nil,
         icon: Icon, action: Action) {
        self.id = id
        self.title = title
        self.category = category
        self.location = location
        self.shortcutLabel = shortcutLabel
        self.icon = icon
        self.action = action
    }
}

/// Every result search can offer, as the configuration enables them.
struct Catalog {
    private(set) var entries: [Entry] = []
    private(set) var items: [SearchItem] = []

    init() {}

    init(folderPaths: [String]) {
        for path in folderPaths {
            let url = URL(filePath: path, directoryHint: .isDirectory)
            let parent = Paths.abbreviated(url.deletingLastPathComponent().path)
            add(Entry(id: "directory:" + path, title: url.lastPathComponent, category: "Folder",
                      location: parent, icon: .file(path), action: .openDiscoveredFolder(path)),
                names: [url.lastPathComponent])
        }
    }

    init(applications: [AppRecord], panes: [SettingsPane], config: Config, caffeineOn: Bool) {
        let features = config.features
        if features.applications { addApplications(applications, filter: config.applications, aliases: config.aliases) }
        if features.systemSettings {
            for pane in panes {
                add(Entry(id: pane.id, title: pane.title, category: "System Settings",
                          icon: .settings(pane.iconSources), action: .openSettings(pane.url)),
                    names: pane.names, synonyms: pane.synonyms)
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
            add(Entry(id: "folder:" + folder.normalizedKey, title: folder.target, category: "Folder",
                      shortcutLabel: folder.key, icon: .file(Paths.expanded(folder.target)), action: .openFolder(folder.target)),
                names: [folder.key], shortcuts: [folder.key], sortTitle: folder.key)
        }
    }

    mutating func append(_ other: Catalog) {
        entries += other.entries
        items += other.items
    }

    private mutating func addApplications(_ applications: [AppRecord], filter: ApplicationFilter, aliases: [Shortcut]) {
        var hidden = filter.exclude
        let visible = applications.filter { app in
            if (app.backgroundOnly && !filter.includeBackground) || (app.agent && !filter.includeAgents) {
                hidden.insert(Search.normalize(app.name))
                return false
            }
            return !filter.exclude.contains(Search.normalize(app.name))
        }
        let byName = Dictionary(grouping: visible) { Search.normalize($0.name) }
        var aliasKeys: [String: [String]] = [:]
        for alias in aliases {
            let target = alias.target.trimmingCharacters(in: .whitespaces)
            let name = Search.normalize(target)
            let matches = byName[name] ?? []
            if matches.isEmpty && hidden.contains(name) { continue }
            if matches.count == 1 {
                aliasKeys[matches[0].path, default: []].append(alias.key)
                continue
            }
            let title = matches.isEmpty
                ? "\(alias.key): no application is named \(target)"
                : "\(alias.key): \(matches.count) applications are named \(target)"
            add(Entry(id: "alias:" + alias.normalizedKey, title: title, category: "Alias",
                      icon: .symbol("exclamationmark.triangle"), action: .nothing),
                names: [], shortcuts: [alias.normalizedKey], exactShortcutOnly: true)
        }
        for app in visible {
            let folder = URL(filePath: app.path, directoryHint: .isDirectory).deletingLastPathComponent().path
            let keys = aliasKeys[app.path]
            add(Entry(id: "app:" + app.path, title: app.name, category: "Application", location: Paths.abbreviated(folder),
                      shortcutLabel: keys?.joined(separator: ", "), icon: .file(app.path), action: .openApplication(app.path)),
                names: [app.name], shortcuts: keys ?? [])
        }
    }

    private func command(_ id: String, _ title: String, symbol: String, _ action: Action) -> Entry {
        Entry(id: "command:" + id, title: title, category: "System", icon: .symbol(symbol), action: action)
    }

    private mutating func add(_ entry: Entry, names: [String], shortcuts: [String] = [],
                              synonyms: [String] = [], exactShortcutOnly: Bool = false, sortTitle: String? = nil) {
        entries.append(entry)
        items.append(SearchItem(id: entry.id, title: sortTitle ?? entry.title, names: names,
                                shortcuts: shortcuts, synonyms: synonyms, exactShortcutOnly: exactShortcutOnly))
    }
}
