import AppKit
import MiniCore
import Testing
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

    @Test func loginPaneFollowsTouchIDWithoutChangingPointingDevices() {
        func loginTitle(_ login: SettingsHardware.Login?) -> String? {
            let mac = SettingsHardware(battery: false, login: login, appleSilicon: true, mouse: true, trackpad: false)
            return SettingsPane.destinations(for: mac).first { $0.bundleID == "com.apple.Touch-ID-Settings.extension" }?.title
        }
        #expect(loginTitle(.password) == "Login Password")
        #expect(loginTitle(.touchID) == "Touch ID & Password")
        #expect(loginTitle(nil) == nil)
    }

    @Test func missingIconsFallBackToThePaneThenTheApp() throws {
        func png(_ icon: Icon) throws -> Data {
            let image = try #require(icon.render(pixels: 48))
            return try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        }
        let pane = try #require(panes.first { $0.title == "Privacy & Security" })
        let missingType = "local.mini.nonexistent-icon"
        let parent = try png(.file(pane.path))
        let app = try png(.file(SettingsPane.app))
        #expect(parent != app)
        #expect(try png(.settings(path: pane.path, type: missingType)) == parent)
        #expect(try png(.settings(path: pane.path, type: "public.data")) == parent)
        #expect(try png(.settings(path: "/no-such-settings-extension.appex", type: missingType)) == app)

        let bundle = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).appex")
        let contents = bundle.appending(path: "Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: bundle) }
        let info = ["CFBundleIdentifier": "local.mini.empty", "CFBundleIconName": "Missing", "CFBundlePackageType": "XPC!"]
        try PropertyListEncoder().encode(info).write(to: contents.appending(path: "Info.plist"))
        #expect(try png(.settings(path: bundle.path, type: nil)) == app)
    }

    @Test func directAndNestedRoutesKeepSeparateLearningAndIcons() throws {
        let parent = try #require(panes.first { $0.title == "Privacy & Security" })
        let child = try #require(panes.first { $0.title == "Full Disk Access" })
        #expect(parent.id == "settings:com.apple.settings.PrivacySecurity.extension")
        #expect(child.url.absoluteString == "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles")
        #expect(child.id != parent.id)
        #expect(child.path == parent.path)
        #expect(child.iconType != parent.iconType)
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

    @Test func batteryUsesTheNativeTypeAndOpensItsOwnRoute() throws {
        let catalog = Catalog(applications: [], panes: panes, config: Config(), caffeineOn: false)
        let entry = try #require(catalog.entries.first { $0.title == "Battery" })
        #expect(entry.icon == .settings(path: "/System/Library/ExtensionKit/Extensions/PowerPreferences.appex",
                                        type: "com.apple.graphic-icon.battery"))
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
