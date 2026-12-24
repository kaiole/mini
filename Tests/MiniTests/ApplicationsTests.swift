import Foundation
import MiniCore
import Testing
@testable import mini

@Suite struct ApplicationsTests {
    @Test func readsLaunchServicesFlagsFromTheTargetAndOmitsMiniCopies() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appending(path: UUID().uuidString)
        let root = base.appending(path: "Applications")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        let target = base.appending(path: "Helper.app")
        let link = root.appending(path: "Helper.app")
        try fm.createDirectory(at: target.appending(path: "Contents"), withIntermediateDirectories: true)
        let info: [String: Any] = ["CFBundleIdentifier": "local.helper", "LSBackgroundOnly": true, "LSUIElement": "1"]
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: target.appending(path: "Contents/Info.plist"))
        try fm.createSymbolicLink(at: link, withDestinationURL: target)

        let apps = Applications.enumerate(excluding: ("/mini.app", nil), roots: [root.path], named: [])
        #expect(apps.count == 1)
        #expect(apps.first?.backgroundOnly == true)
        #expect(apps.first?.agent == true)
        #expect(Applications.enumerate(excluding: ("/mini.app", "local.helper"), roots: [root.path], named: []).isEmpty)
    }

    @Test func filtersBeforeMatchingApplicationsAndAliases() throws {
        let apps = [
            AppRecord(path: "/Helper.app", name: "Helper", backgroundOnly: true),
            AppRecord(path: "/Agent.app", name: "Agent", agent: true),
            AppRecord(path: "/Both.app", name: "Both", backgroundOnly: true, agent: true),
            AppRecord(path: "/Books.app", name: "Books"),
            AppRecord(path: "/Other/Books.app", name: "Books"),
            AppRecord(path: "/Bookshelf.app", name: "Bookshelf"),
        ]
        func titles(_ config: Config) -> [String] {
            Catalog(applications: apps, panes: [], config: config, caffeineOn: false).entries
                .filter { $0.category == "Application" || $0.category == "Alias" }.map(\.title)
        }
        var config = try Config.parse("""
        [applications]
        exclude = [" books "]
        [aliases]
        read = "Books"
        link = "Helper"
        """)
        #expect(titles(config) == ["Agent", "Bookshelf"])
        config.applications.includeBackground = true
        #expect(titles(config) == ["Helper", "Agent", "Both", "Bookshelf"])
        config.applications.includeAgents = false
        #expect(titles(config) == ["Helper", "Bookshelf"])
        config.applications.exclude.insert("helper")
        #expect(titles(config) == ["Bookshelf"])
        config.features.applications = false
        #expect(titles(config).isEmpty)
    }

    @Test func hiddenAppsAndHiddenLinksToAppsAreIncluded() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appending(path: UUID().uuidString)
        let root = base.appending(path: "Applications")
        let app = root.appending(path: "Editor.app")
        let target = base.appending(path: "Browser.app")
        let link = root.appending(path: "Browser.app")
        try fm.createDirectory(at: app, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        try fm.createDirectory(at: target, withIntermediateDirectories: false)
        try fm.createSymbolicLink(at: link, withDestinationURL: target)
        try #require(chflags(app.path, UInt32(UF_HIDDEN)) == 0)
        try #require(lchflags(link.path, UInt32(UF_HIDDEN)) == 0)

        let apps = Applications.enumerate(excluding: ("/mini.app", nil), roots: [root.path], named: [])
        #expect(apps.map(\.name).sorted() == ["Browser", "Editor"])
    }
}
