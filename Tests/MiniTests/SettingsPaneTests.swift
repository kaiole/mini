import AppKit
import MiniCore
import Testing
import UniformTypeIdentifiers
@testable import mini

private let laptop = SettingsHardware(battery: true, login: .touchID, appleSilicon: true, mouse: false, trackpad: true)
private let desktop = SettingsHardware(battery: false, login: .password, appleSilicon: false, mouse: true, trackpad: false)

@Suite struct SettingsPaneTests {
    let panes = SettingsPane.destinations(for: laptop)

    @Test func hardwareSelectsOneRepresentationPerRoute() {
        let other = SettingsPane.destinations(for: desktop)
        let mobile: Set = ["Battery", "Touch ID & Password", "Apple Intelligence & Siri", "Personal Voice", "Trackpad"]
        let stationary: Set = ["Energy Saver", "Login Password", "Siri", "Mouse"]
        let a = Set(panes.map(\.title)), b = Set(other.map(\.title))
        #expect(a.subtracting(b) == mobile)
        #expect(b.subtracting(a) == stationary)
        for list in [panes, other] {
            #expect(Set(list.map(\.id)).count == list.count)
            #expect(Set(list.map(\.url)).count == list.count)
        }
        #expect(other.allSatisfy { !$0.synonyms.contains("charging") && !$0.synonyms.contains("fingerprint") })
    }

    @Test func trackpadAdvertisingMouseUsageIsNotASeparateMouse() {
        let mouse = ["DeviceUsagePage": 1, "DeviceUsage": 2]
        let trackpad = ["DeviceUsagePage": 13, "DeviceUsage": 5]
        #expect(PointingDevice(usages: [mouse, trackpad]) == .trackpad)
        #expect(PointingDevice(usages: [trackpad]) == .trackpad)
        #expect(PointingDevice(usages: [mouse]) == .mouse)
        #expect(PointingDevice(usages: []) == nil)
    }

    @Test func loginPaneFollowsTouchIDWithoutChangingPointingDevices() {
        func loginTitle(_ login: SettingsHardware.Login?) -> String? {
            let mac = SettingsHardware(battery: false, login: login, appleSilicon: true, mouse: true, trackpad: false)
            return SettingsPane.destinations(for: mac).first { $0.bundleID == "com.apple.Touch-ID-Settings.extension" }?.title
        }
        #expect(loginTitle(.password) == "Login Password")
        #expect(loginTitle(.touchID) == "Touch ID & Password")
        #expect(loginTitle(nil) == nil)
    }

    private let renderer = IconRenderer(pixels: 48)

    private func png(_ image: CGImage) throws -> Data {
        try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
    }

    private func png(_ icon: Icon) throws -> Data {
        try png(#require(renderer.render(icon)))
    }

    @Test func missingIconsFallBackToThePaneThenTheApp() throws {
        let pane = try #require(panes.first { $0.title == "Privacy & Security" })
        let missingType = "local.mini.nonexistent-icon"
        let parent = try png(.file(pane.path))
        let app = try png(.file(SettingsPane.app))
        #expect(parent != app)
        #expect(try png(.settings([.type(missingType)] + pane.iconSources)) == parent)
        #expect(try png(.settings([.type("public.data")] + pane.iconSources)) == parent)
        #expect(try png(.settings([.type(missingType), .bundle("/no-such-settings-extension.appex")])) == app)

        let bundle = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).appex")
        let contents = bundle.appending(path: "Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bundle) }
        let info = ["CFBundleIdentifier": "local.mini.empty", "CFBundleIconName": "Missing", "CFBundlePackageType": "XPC!"]
        try PropertyListEncoder().encode(info).write(to: contents.appending(path: "Info.plist"))
        #expect(try png(.settings([.bundle(bundle.path)])) == app)
    }

    @Test func separateExtensionsFallBackToTheirParentPanes() throws {
        for (title, parentTitle) in [("Storage", "General"), ("Background Security Improvements", "Privacy & Security")] {
            let child = try #require(panes.first { $0.title == title })
            let parent = try #require(panes.first { $0.title == parentTitle })
            try #require(child.iconSources == [.bundle(child.path)] + parent.iconSources)
            let fallback = try png(.settings(parent.iconSources))
            #expect(try fallback != png(.file(SettingsPane.app)))
            var sources = child.iconSources
            sources[0] = .bundle("/no-such-settings-extension.appex")
            #expect(try png(.settings(sources)) == fallback)
        }
    }

    @Test func directAndNestedRoutesKeepSeparateLearningAndIcons() throws {
        let parent = try #require(panes.first { $0.title == "Privacy & Security" })
        let child = try #require(panes.first { $0.title == "Full Disk Access" })
        #expect(parent.id == "settings:com.apple.settings.PrivacySecurity.extension")
        #expect(child.url.absoluteString == "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles")
        #expect(child.id != parent.id)
        #expect(child.path == parent.path)
        #expect(child.iconSources.dropFirst().elementsEqual(parent.iconSources))
        #expect(panes.first { $0.title == "Keyboard Shortcuts" }?.url.absoluteString == "x-apple.systempreferences:com.apple.Keyboard-Settings.extension?Shortcuts")
    }

    @Test func queriesFindOneNamedDestination() {
        let catalog = Catalog(applications: [], panes: panes, config: Config(), caffeineOn: false)
        for (query, title) in [
            ("battery", "Battery"), ("charg", "Battery"), ("wifi", "Wi-Fi"), ("wi-fi", "Wi-Fi"),
            ("disk space", "Storage"), ("backup", "Time Machine"), ("startup apps", "Login Items & Extensions"),
            ("volume", "Sound"), ("brightness", "Displays"), ("dark mode", "Appearance"), ("fingerprint", "Touch ID & Password"),
            ("screen recording", "Screen & System Audio Recording"), ("privacy", "Privacy & Security"),
            ("accessibility", "Accessibility"), ("accessibility permissions", "Accessibility Permissions"),
        ] {
            let results = Search.results(for: query, in: catalog.items, fuzzy: true, learned: nil).map { catalog.entries[$0].title }
            #expect(results.first == title, "query: \(query)")
            #expect(results.filter { $0 == title }.count == 1)
        }
    }

    @Test func laterWordsOfDisplayedNamesOutrankSynonymPrefixesButAliasWordsDoNot() throws {
        let config = try Config.parse("""
        [aliases]
        "my volume" = "Music"
        [folders]
        "Work Volume" = "/Volumes/Work"
        """)
        let music = AppRecord(path: "/System/Applications/Music.app", name: "Music")
        let catalog = Catalog(applications: [music], panes: panes, config: config, caffeineOn: false)
        let results = Search.results(for: "vol", in: catalog.items, fuzzy: false, learned: nil)
        #expect(results.map { catalog.entries[$0].title } == ["Work Volume", "Sound", "Music"])
    }

    @Test func nativeArtworkTakesPriorityOverThePaneAndApp() throws {
        let catalog = Catalog(applications: [], panes: panes, config: Config(), caffeineOn: false)
        for (title, identifier, fallback) in [
            ("Battery", "com.apple.graphic-icon.battery", SettingsPane.app),
            ("Full Disk Access", "com.apple.settings.PrivacySecurity.extension.privacy-allfiles",
             "/System/Library/ExtensionKit/Extensions/SecurityPrivacyExtension.appex"),
        ] {
            let entry = try #require(catalog.entries.first { $0.title == title })
            let type = try #require(UTType(identifier))
            var rect = NSRect(x: 0, y: 0, width: 48, height: 48)
            let native = try #require(NSWorkspace.shared.icon(for: type).cgImage(forProposedRect: &rect, context: nil, hints: nil))
            let rendered = try png(entry.icon)
            #expect(try rendered == png(native))
            #expect(try rendered != png(.file(fallback)))
        }
        let management = try #require(catalog.entries.first { $0.title == "App Management" })
        #expect(try png(management.icon) == png(.file("/System/Applications/App Store.app")))
    }

    @Test func batteryOpensItsOwnRoute() throws {
        let catalog = Catalog(applications: [], panes: panes, config: Config(), caffeineOn: false)
        let entry = try #require(catalog.entries.first { $0.title == "Battery" })
        #expect(entry.action == .openSettings(URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")!))
    }

    @Test func disablingSettingsRemovesPagesAndSynonyms() {
        var config = Config()
        config.features.systemSettings = false
        let catalog = Catalog(applications: [], panes: panes, config: config, caffeineOn: false)
        #expect(!catalog.entries.contains { $0.category == "System Settings" })
        #expect(Search.results(for: "charging", in: catalog.items, fuzzy: true, learned: nil).isEmpty)
    }
}
