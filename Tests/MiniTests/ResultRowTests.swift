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
