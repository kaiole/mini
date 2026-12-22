import Foundation
import Testing
@testable import MiniCore

private func titles(_ query: String, _ items: [SearchItem], fuzzy: Bool = true, learned: Learned? = nil) -> [String] {
    Search.results(for: query, in: items, fuzzy: fuzzy, learned: learned).map { items[$0].title }
}

private func apps(_ names: String...) -> [SearchItem] {
    names.map { SearchItem(id: "app:" + $0, title: $0, names: [$0]) }
}

@Suite struct SearchTests {
    let catalog = apps("Activity Monitor", "Safari", "Visual Studio Code", "Stocks", "Storage", "Calculator", "Xcode")

    @Test func emptyQueryHasNoResults() {
        #expect(titles("", catalog).isEmpty)
        #expect(titles("   ", catalog).isEmpty)
    }

    @Test func caseAndSurroundingWhitespaceAreIgnored() {
        #expect(titles("  SAFARI ", catalog) == ["Safari"])
    }

    @Test func fuzzyFindsInitialsAndLettersInOrder() {
        #expect(titles("am", catalog).first == "Activity Monitor")
        #expect(titles("sfr", catalog) == ["Safari"])
    }

    @Test func fuzzyOffNeedsContiguousText() {
        #expect(titles("sfr", catalog, fuzzy: false).isEmpty)
        #expect(!titles("am", catalog, fuzzy: false).contains("Activity Monitor"))
        #expect(titles("onit", catalog, fuzzy: false) == ["Activity Monitor"])
    }

    @Test func laterWordPrefixRanksAboveContiguousText() {
        // Xcode contains "code" but not at a word start.
        #expect(titles("code", catalog) == ["Visual Studio Code", "Xcode"])
    }

    @Test func rankOrder() {
        let items = [
            SearchItem(id: "g", title: "Overseas", names: ["Overseas"]),
            SearchItem(id: "f", title: "Envsx", names: ["Envsx"]),
            SearchItem(id: "e", title: "Very Slow", names: ["Very Slow"]),
            SearchItem(id: "prefix", title: "Zoom", names: ["Zoom"], synonyms: ["vsync"]),
            SearchItem(id: "d", title: "Big vs", names: ["Big vs"]),
            SearchItem(id: "c", title: "vsx", names: ["vsx"]),
            SearchItem(id: "exact", title: "Displays", names: ["Displays"], synonyms: ["vs"]),
            SearchItem(id: "b", title: "vs", names: ["vs"]),
            SearchItem(id: "a", title: "Other", names: ["Other"], shortcuts: ["vs"]),
        ]
        let expected = ["Other", "vs", "Displays", "vsx", "Big vs", "Zoom", "Very Slow", "Envsx", "Overseas"]
        #expect(titles("vs", items) == expected)
        var learned = Learned()
        learned.record(query: "vs", id: "prefix")
        #expect(titles("vs", items, learned: learned) == expected)
    }

    @Test func synonymsRankBelowNamesAndDoNotFuzzyMatch() {
        let items = apps("Sleep", "Sleep Timer", "Display Sleep") + [
            SearchItem(id: "pane", title: "Lock Screen Settings", names: ["Lock Screen Settings"],
                       synonyms: ["Sleep", "sleep timer"]),
        ]
        var learned = Learned()
        learned.record(query: "sleep", id: "pane")
        #expect(titles("sleep", items, learned: learned) == ["Sleep", "Lock Screen Settings", "Sleep Timer", "Display Sleep"])
        #expect(titles("sle", items, fuzzy: false) == ["Sleep", "Sleep Timer", "Display Sleep", "Lock Screen Settings"])
        #expect(!titles("slp", items).contains("Lock Screen Settings"))
        #expect(!titles("timer", items).contains("Lock Screen Settings"))
    }

    @Test func eachDestinationOnceEvenWhenNameAndAliasMatch() {
        let items = [SearchItem(id: "t", title: "Terminal", names: ["Terminal"], shortcuts: ["term"])]
        #expect(titles("term", items) == ["Terminal"])
    }

    @Test func exactOnlyShortcutMatchesOnlyItsKey() {
        let items = [SearchItem(id: "alias:obs", title: "obs: no application is named Obsidian", names: [],
                                shortcuts: ["obs"], exactShortcutOnly: true)]
        #expect(titles("obs", items).count == 1)
        #expect(titles("ob", items).isEmpty)
    }

    @Test func tiesBreakByName() {
        #expect(titles("sto", catalog).prefix(2) == ["Stocks", "Storage"])
    }

    @Test func lastSelectionForTheQueryComesFirst() {
        var learned = Learned()
        learned.record(query: "sto", id: "app:Storage")
        #expect(titles("sto", catalog, learned: learned).prefix(2) == ["Storage", "Stocks"])
        learned.record(query: "st", id: "app:Stocks")
        learned.record(query: "s", id: "app:Stocks")
        // Stocks now has more selections, but Storage was last chosen for "sto".
        #expect(titles("sto", catalog, learned: learned).prefix(2) == ["Storage", "Stocks"])
    }

    @Test func choosingForOneQueryCountsAsASelectionForAnother() {
        var learned = Learned()
        learned.record(query: "sto", id: "app:Storage")
        #expect(titles("st", catalog, learned: learned).prefix(2) == ["Storage", "Stocks"])
    }

    @Test func learningIsUnusedWhenOff() {
        var learned = Learned()
        learned.record(query: "sto", id: "app:Storage")
        #expect(titles("sto", catalog, learned: nil).prefix(2) == ["Stocks", "Storage"])
    }

    @Test func learningNeverReordersAcrossRanks() {
        var learned = Learned()
        learned.record(query: "code", id: "app:Xcode")
        #expect(titles("code", catalog, learned: learned) == ["Visual Studio Code", "Xcode"])
    }

    @Test func learnedFileUsesSnakeCaseKeys() throws {
        var learned = Learned()
        learned.record(query: "Sto ", id: "app:Stocks")
        let json = String(decoding: try JSONEncoder().encode(learned), as: UTF8.self)
        #expect(json.contains(#""last_selection":{"sto":"app:Stocks"}"#))
    }
}
