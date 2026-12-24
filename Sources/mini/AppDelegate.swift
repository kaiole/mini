import AppKit
import MiniCore

/// Connects the parts: configuration, shortcut, catalog, panel and actions. Everything here runs
/// on the main thread.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// One per copy of mini.app's bundle identifier, and per executable for a mini run outside a bundle.
    private static let instanceName =
        "\(Bundle.main.bundleIdentifier ?? Bundle.main.executablePath ?? "mini").instance" as CFString

    private let launchedAtLogin: Bool
    private var launching = true
    private let settings = SettingsStore()
    private let hotkeys = HotkeyCenter()
    private let applications = Applications()
    private let folders = FolderIndex()
    private let devices = SettingsDevices()
    private let learnedStore = LearnedStore()
    private let caffeine = Caffeine()
    private let icons = IconCache()
    private lazy var panel = PanelController(icons: icons)
    private var catalog = Catalog()
    private var hotkeyMessage: String?
    private var loginMessage: String?
    private var appliedLaunchAtLogin: Bool?
    private var spotlightWatcher: PathWatcher?
    /// Holding this port is being the one mini. See docs/spec/launcher.md#one-mini-at-a-time.
    private var instancePort: CFMessagePort?

    init(launchedAtLogin: Bool) {
        self.launchedAtLogin = launchedAtLogin
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if handOffToRunningInstance() { return }

        settings.loadNow()
        learnedStore.load()
        applications.start()

        panel.search = { [unowned self] query in self.results(for: query) }
        panel.activate = { [unowned self] entry, query in self.activate(entry, query: query) }
        panel.standingMessage = { [unowned self] in self.pressingMessage ?? self.loginMessage }
        panel.returnFocus = {
            if NSApp.isActive { NSApp.hide(nil) }
        }
        panel.opened = { [unowned self] in
            self.recheckLoginItem()
            // A directory listing can prompt for permission. At launch wait for the first query.
            if !self.launching { self.folders.refresh() }
        }
        panel.confirmed = { [unowned self] entry, command, query in
            command.send { failure in
                if let failure { self.panel.showFailure(query: query, message: failure) }
            }
        }
        hotkeys.onPress = { [unowned self] in self.panel.toggle() }
        icons.onLoad = { [unowned self] icon in self.panel.iconLoaded(icon) }
        devices.onChange = { [unowned self] in self.catalogChanged() }
        folders.onChange = { [unowned self] in self.catalogChanged() }
        folders.onDenied = { [unowned self] path in
            self.panel.showDiscoveryError("mini cannot read \(Paths.abbreviated(path)).")
        }
        applications.onChange = { [unowned self] in self.configurationChanged() }
        settings.onChange = { [unowned self] in self.configurationChanged() }

        configurationChanged()
        settings.startWatching()
        spotlightWatcher = PathWatcher(paths: { SpotlightShortcut.watchedPaths }) { [weak self] in
            self?.applyHotkey()
            self?.panel.refresh()
        }
        spotlightWatcher?.start()
        // AppKit holds a distributed notification back from an app that is not active, as mini rarely
        // is, unless the observer asks for it at once.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(keyboardLayoutChanged), name: HotkeyCenter.layoutChanged, object: nil,
            suspensionBehavior: .deliverImmediately)

        if !launchedAtLogin || pressingMessage != nil { panel.show() }
        launching = false
    }

    /// What a login launch opens the panel to show. The Login Items message waits for the next opening.
    private var pressingMessage: String? {
        settings.configDiagnostic ?? settings.themeDiagnostic ?? hotkeyMessage
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panel.show()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        devices.stop()
        caffeine.stop()
        learnedStore.flush()
    }

    /// Claims the one instance's name. When another mini holds it, that one shows its panel, unless
    /// this is a login launch, and this one exits.
    private func handOffToRunningInstance() -> Bool {
        var context = CFMessagePortContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                           retain: nil, release: nil, copyDescription: nil)
        if let port = CFMessagePortCreateLocal(nil, Self.instanceName, { _, _, _, info in
            guard let info else { return nil }
            let delegate = Unmanaged<AppDelegate>.fromOpaque(info).takeUnretainedValue()
            MainActor.assumeIsolated { delegate.panel.show() }
            return nil
        }, &context, nil) {
            CFRunLoopAddSource(CFRunLoopGetMain(), CFMessagePortCreateRunLoopSource(nil, port, 0), .commonModes)
            instancePort = port
            return false
        }
        // No mini answers to the name, so the port failed for another reason: run without it.
        guard let running = CFMessagePortCreateRemote(nil, Self.instanceName) else { return false }
        if !launchedAtLogin { CFMessagePortSendRequest(running, 0, nil, 1, 0, nil, nil) }
        NSApp.terminate(nil)
        return true
    }

    // MARK: Configuration

    private func configurationChanged() {
        let config = settings.config
        applyHotkey()
        // Defaults that stand in for a rejected file leave Login Items alone.
        // See docs/spec/configuration.md#editing-and-recovery.
        if settings.configAccepted, appliedLaunchAtLogin != config.launchAtLogin {
            appliedLaunchAtLogin = config.launchAtLogin
            loginMessage = LoginItem.apply(config.launchAtLogin)
        }
        if !config.features.caffeine { caffeine.stop() }
        if config.features.systemSettings { devices.start() } else { devices.stop() }
        panel.apply(theme: settings.theme, maxResults: config.maxResults)
        folders.configure(config.folderSearch, visible: panel.isVisible)
        catalogChanged()
    }

    private func catalogChanged() {
        rebuildCatalog()
        panel.refresh()
    }

    private func rebuildCatalog() {
        catalog = Catalog(applications: applications.records, panes: devices.panes,
                          config: settings.config, caffeineOn: caffeine.isOn)
        if settings.theme.results.showIcons {
            icons.load(catalog.entries.compactMap {
                if case .symbol = $0.icon { return nil }
                if case .openFolder = $0.action { return nil }
                return $0.icon
            })
        }
        catalog.append(folders.catalog)
    }

    private func applyHotkey() {
        let wanted = settings.config.hotkey
        switch hotkeys.request(wanted) {
        case .active:
            hotkeyMessage = nil
        case .heldBySpotlight:
            hotkeyMessage = "Spotlight uses \(wanted). Turn it off in System Settings → Keyboard → Keyboard Shortcuts → Spotlight, or set another hotkey in config.toml."
                + keptShortcut
        case .refused:
            hotkeyMessage = "macOS refused \(wanted) as mini's shortcut. Set another hotkey in config.toml." + keptShortcut
        }
    }

    private var keptShortcut: String {
        hotkeys.active.map { " mini still opens with \($0)." } ?? ""
    }

    @objc private func keyboardLayoutChanged() {
        applyHotkey()
        panel.refresh()
    }

    /// Reads the login item's state again once the panel is open, since macOS does not say when the
    /// user allows or turns off mini in System Settings. The answer comes from another process, so
    /// it is asked for off the main thread.
    /// See docs/spec/launcher.md#nothing-unbounded-between-a-key-and-the-screen.
    private func recheckLoginItem() {
        guard let wanted = appliedLaunchAtLogin, wanted || loginMessage != nil else { return }
        DispatchQueue.global(qos: .utility).async {
            let status = LoginItem.status()
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard self.appliedLaunchAtLogin == wanted else { return }
                    let message = LoginItem.message(wanted: wanted, status: status, current: self.loginMessage)
                    guard message != self.loginMessage else { return }
                    self.loginMessage = message
                    self.panel.refresh()
                }
            }
        }
    }

    // MARK: Search

    private func results(for query: String) -> [Entry] {
        if !query.isEmpty { folders.refreshIfNeeded() }
        let config = settings.config
        let learned = config.learnPreferences ? learnedStore.learned : nil
        return Search.results(for: query, in: catalog.items, fuzzy: config.fuzzy, learned: learned)
            .map { catalog.entries[$0] }
    }

    // MARK: Actions

    private func activate(_ entry: Entry, query: String) {
        let fm = FileManager.default
        switch entry.action {
        case .nothing:
            return
        case .openApplication(let path):
            guard fm.fileExists(atPath: path) else {
                panel.showActionError("\(entry.title) is no longer at \(Paths.abbreviated(path)).")
                return
            }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            panel.dismiss(.activation)
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: configuration) { _, error in
                let failure = error.map { "\(entry.title) did not open: \($0.localizedDescription)" }
                DispatchQueue.main.async { MainActor.assumeIsolated { self.finish(entry, query: query, failure: failure) } }
            }
        case .openSettings(let url):
            panel.dismiss(.activation)
            NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                let failure = error.map { "System Settings did not open \(entry.title): \($0.localizedDescription)" }
                DispatchQueue.main.async { MainActor.assumeIsolated { self.finish(entry, query: query, failure: failure) } }
            }
        case .openDiscoveredFolder(let path):
            guard folders.canOpen(path) else {
                panel.showActionError("\(Paths.abbreviated(path)) is no longer available in folder search.")
                return
            }
            openInFinder(URL(filePath: path, directoryHint: .isDirectory), entry: entry, query: query)
        case .openFolder(let target):
            let path = Paths.expanded(target)
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDirectory) else {
                panel.showActionError("\(target) does not exist.")
                return
            }
            guard isDirectory.boolValue else {
                panel.showActionError("\(target) is not a folder.")
                return
            }
            openInFinder(URL(fileURLWithPath: path, isDirectory: true), entry: entry, query: query)
        case .openTrash:
            openInFinder(URL(fileURLWithPath: Paths.home + "/.Trash", isDirectory: true), entry: entry, query: query)
        case .openConfig:
            do {
                try fm.createDirectory(atPath: Paths.configDirectory, withIntermediateDirectories: true)
            } catch {
                panel.showActionError("mini could not create \(Paths.abbreviated(Paths.configDirectory)): \(error.localizedDescription)")
                return
            }
            openInFinder(URL(fileURLWithPath: Paths.configDirectory, isDirectory: true), entry: entry, query: query)
        case .sleep, .displaySleep:
            let argument = entry.action == .sleep ? "sleepnow" : "displaysleepnow"
            panel.dismiss(.command)
            SystemCommands.pmset(argument) { [weak self] succeeded in
                self?.finish(entry, query: query, failure: succeeded ? nil : "macOS did not carry out \(entry.title).")
            }
        case .lock:
            guard let lock = SystemCommands.lockScreen else { return }
            panel.dismiss(.command)
            // What the return value of SACLockScreenImmediate means is not known.
            _ = lock()
            finish(entry, query: query, failure: nil)
        case .power(let command):
            // Nothing is learned: mini is not told whether the apps let the request through.
            panel.askConfirmation(entry, command)
        case .toggleCaffeine:
            if caffeine.isOn {
                caffeine.stop()
            } else if !caffeine.start() {
                panel.showActionError("macOS did not allow Caffeine to keep the Mac awake.")
                return
            }
            panel.dismiss(.command)
            finish(entry, query: query, failure: nil)
            rebuildCatalog()
        case .quit:
            panel.dismiss(.activation)
            NSApp.terminate(nil)
        }
    }

    private func openInFinder(_ url: URL, entry: Entry, query: String) {
        panel.dismiss(.activation)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.open([url], withApplicationAt: URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"),
                                configuration: configuration) { _, error in
            let failure = error.map { "Finder did not open \(Paths.abbreviated(url.path)): \($0.localizedDescription)" }
            DispatchQueue.main.async { MainActor.assumeIsolated { self.finish(entry, query: query, failure: failure) } }
        }
    }

    /// Learns from an action that succeeded, or shows the panel again with why it did not.
    private func finish(_ entry: Entry, query: String, failure: String?) {
        if let failure {
            panel.showFailure(query: query, message: failure)
        } else if settings.config.learnPreferences {
            learnedStore.record(query: query, id: entry.id)
        }
    }
}
