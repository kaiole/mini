import MiniCore
import Testing
@testable import mini

@Suite struct ResultRowTests {
    private func results(_ query: String, in catalog: Catalog, showCategory: Bool = false) -> [ResultRow] {
        let matches = Search.results(for: query, in: catalog.items, fuzzy: false, learned: nil)
        return ResultRow.rows(for: matches.map { catalog.entries[$0] }, showCategory: showCategory)
    }

    @Test func appNamesAndAliasesShowTheSameShortcutsInConfigOrder() throws {
        let config = try Config.parse("""
        [aliases]
        tty = "Ghostty"
        Term = "Ghostty"
        """)
        let apps = [AppRecord(path: "/Applications/Ghostty.app", name: "Ghostty"),
                    AppRecord(path: "/Applications/Safari.app", name: "Safari")]
        let catalog = Catalog(applications: apps, panes: [], config: config, caffeineOn: false)
        for query in ["Ghostty", "tty", "term"] {
            for showCategory in [false, true] {
                let rows = results(query, in: catalog, showCategory: showCategory)
                #expect(rows.map(\.entry.title) == ["Ghostty"])
                #expect(rows.first?.detail == "tty, Term")
            }
        }
        #expect(results("Safari", in: catalog).map(\.detail) == [nil])
        #expect(results("Safari", in: catalog, showCategory: true).map(\.detail) == ["Application"])
    }

    @Test func matchingAndOrderingUseFolderKeysNotPaths() throws {
        let config = try Config.parse("""
        [folders]
        Work = "~/Zebra"
        World = "~/Atlas"
        Workshop = "~/Zebra"
        """)
        let catalog = Catalog(applications: [], panes: [], config: config, caffeineOn: false)
        let rows = results("wor", in: catalog, showCategory: true)
        #expect(rows.map(\.entry.title) == ["~/Zebra", "~/Zebra", "~/Atlas"])
        #expect(rows.map(\.detail) == ["Work", "Workshop", "World"])
        #expect(rows.map(\.entry.id) == ["folder:work", "folder:workshop", "folder:world"])
        #expect(rows.first?.entry.action == .openFolder("~/Zebra"))
        #expect(results("zebra", in: catalog).isEmpty)
    }

    @Test func discoveredFoldersMatchByNameAndShowParentsWithoutChangingShortcuts() throws {
        let config = try Config.parse("""
        [folders]
        atlas = "~/Other"
        [applications]
        exclude = ["Atlas"]
        """)
        let folders = Catalog(folderPaths: [Paths.home + "/Projects/Atlas", "/Volumes/Work/Atlas", "/Other/Zebra"])
        var catalog = Catalog(applications: [], panes: [], config: config, caffeineOn: false)
        catalog.append(folders)
        let rows = results("atlas", in: catalog)
        #expect(rows.map(\.entry.title) == ["~/Other", "Atlas", "Atlas"])
        #expect(rows.map(\.detail) == ["atlas", "~/Projects", "/Volumes/Work"])
        #expect(rows.last?.entry.action == .openDiscoveredFolder("/Volumes/Work/Atlas"))
        #expect(Set(rows.map(\.entry.id)).count == 3)
        #expect(results("projects", in: catalog).isEmpty)
        for showCategory in [false, true] {
            #expect(results("zebra", in: catalog, showCategory: showCategory).map(\.detail) == ["/Other"])
        }
        #expect(results("other", in: catalog).isEmpty)
    }

    @Test func matchingFolderAndApplicationInOneParentShowTheirCategories() throws {
        let app = AppRecord(path: "/Applications/Atlas.app", name: "Atlas")
        var catalog = Catalog(applications: [app], panes: [], config: Config(), caffeineOn: false)
        catalog.append(Catalog(folderPaths: ["/Applications/Atlas"]))
        for showCategory in [false, true] {
            let rows = results("atlas", in: catalog, showCategory: showCategory)
            #expect(rows.map(\.detail) == ["Application · /Applications", "Folder · /Applications"])
        }
    }

    @Test func unrelatedKeysForTheSamePathDoNotHideCloserMatches() throws {
        let prefix = "Quarterly " + String(repeating: "W", count: 28)
        let config = try Config.parse("""
        [folders]
        "\(prefix) A" = "~/Developer/Projects/mini/Documentation"
        "\(prefix) B" = "~/Developer/Projects/mini/Documentation"
        "Quarterly tips" = "~/Developer/Projects/mini/Documentation"
        """)
        let catalog = Catalog(applications: [], panes: [], config: config, caffeineOn: false)
        let rows = results("quarterly", in: catalog)
        let keys = rows.filter { $0.detail?.hasPrefix(prefix) == true }
        #expect(keys.map(\.abbreviatedDetail) == ["…W…A", "…W…B"])
    }

    @Test func aLiteralEllipsisDoesNotHideTheEndOfAShorterKey() throws {
        let config = try Config.parse("""
        [folders]
        "Quarterly W…A" = "~/Work"
        "Quarterly W…AA" = "~/Work"
        "Quarterly tips" = "~/Work"
        """)
        let catalog = Catalog(applications: [], panes: [], config: config, caffeineOn: false)
        let rows = results("quarterly", in: catalog).filter { $0.detail?.contains("W") == true }
        try #require(rows.count == 2)
        #expect(rows[0].abbreviatedDetail != rows[1].abbreviatedDetail)
    }

    @Test func abbreviatedKeysCannotImpersonateFullKeys() throws {
        let long = "…WW" + String(repeating: "Q", count: 32)
        let config = try Config.parse("""
        [folders]
        "…W…" = "~/Work"
        "\(long)" = "~/Work"
        "\(long) X" = "~/Work"
        """)
        let catalog = Catalog(applications: [], panes: [], config: config, caffeineOn: false)
        let rows = results("…w", in: catalog)
        try #require(rows.count == 3)
        let full = Set(rows.compactMap(\.detail))
        for row in rows where row.abbreviatedDetail != row.detail {
            let key = try #require(row.abbreviatedDetail)
            #expect(!full.contains(key))
        }
    }

    @Test func duplicateTitlesTakePriorityOverAppAliasesAndHiddenCategories() throws {
        let config = try Config.parse("""
        [aliases]
        bin = "Trash"
        """)
        let app = AppRecord(path: "/Applications/Trash.app", name: "Trash")
        let catalog = Catalog(applications: [app], panes: [], config: config, caffeineOn: false)
        let rows = results("Trash", in: catalog)
        #expect(rows.map(\.detail) == ["/Applications", "System"])
        #expect(results("bin", in: catalog).map(\.detail) == ["bin"])
    }
}
