import AppKit
import MiniCore
import Testing
@testable import mini

@MainActor
@Suite struct ResultCellTests {
    @Test func keysSharingAShortPathCanUseTheSpaceBesideIt() throws {
        let prefix = String(repeating: "W", count: 28)
        let config = try Config.parse("""
        [folders]
        "\(prefix) A" = "~/D"
        "\(prefix) B" = "~/D"
        """)
        let catalog = Catalog(applications: [], panes: [], config: config, caffeineOn: false)
        let folders = catalog.entries.filter { $0.title == "~/D" }
        let rows = ResultRow.rows(for: folders, showCategory: false)
        try #require(rows.count == 2)
        let cell = ResultCell()
        cell.frame = NSRect(x: 0, y: 0, width: 622, height: 36)
        for row in rows {
            cell.configure(row: row, icon: nil, style: RowStyle(), selected: false)
            cell.layoutSubtreeIfNeeded()
            let labels = cell.subviews.compactMap { $0 as? NSTextField }
            let title = try #require(labels.first { $0.stringValue == "~/D" })
            let key = try #require(labels.first { $0.stringValue == row.detail })
            #expect(title.frame.maxX < key.frame.minX)
            #expect(title.alignmentRect(forFrame: title.frame).width >= title.attributedStringValue.size().width)
            #expect(key.alignmentRect(forFrame: key.frame).width >= key.attributedStringValue.size().width)
        }
    }

    @Test func narrowRowsKeepTheDifferenceBetweenFolderKeys() throws {
        let path = "~/Developer/Projects/mini/Documentation"
        let prefix = "Quarterly planning docs "
        let suffix = " for the shared operations handbook"
        let config = try Config.parse("""
        [folders]
        "\(prefix)A\(suffix)" = "\(path)"
        "\(prefix)B\(suffix)" = "\(path)"
        """)
        let catalog = Catalog(applications: [], panes: [], config: config, caffeineOn: false)
        let folders = catalog.entries.filter { $0.title == path }
        let rows = ResultRow.rows(for: folders, showCategory: false)
        try #require(rows.count == 2)
        let cell = ResultCell()
        for (row, letter) in zip(rows, ["A", "B"]) {
            cell.frame = NSRect(x: 0, y: 0, width: 622, height: 36)
            cell.configure(row: row, icon: nil, style: RowStyle(), selected: false)
            cell.layoutSubtreeIfNeeded()
            let labels = cell.subviews.compactMap { $0 as? NSTextField }
            let key = try #require(labels.first { $0.stringValue != path })
            #expect(key.stringValue.hasPrefix("…" + letter))
            #expect(key.lineBreakMode == .byTruncatingTail)
            cell.setFrameSize(NSSize(width: 1200, height: 36))
            cell.layoutSubtreeIfNeeded()
            #expect(key.stringValue == prefix + letter + suffix)
        }
    }

    @Test func longFolderPathTruncatesInTheMiddleAndLeavesRoomForTheKey() throws {
        let path = "~/Developer/Projects/mini/Documentation"
        let config = try Config.parse("""
        [folders]
        docs = "\(path)"
        """)
        let catalog = Catalog(applications: [], panes: [], config: config, caffeineOn: false)
        let rows = ResultRow.rows(for: catalog.entries, showCategory: false)
        let folder = try #require(rows.first { $0.entry.id == "folder:docs" })
        let cell = ResultCell()
        cell.frame = NSRect(x: 0, y: 0, width: 280, height: 36)
        cell.configure(row: folder, icon: nil, style: RowStyle(), selected: true)
        cell.layoutSubtreeIfNeeded()

        let labels = cell.subviews.compactMap { $0 as? NSTextField }
        let title = try #require(labels.first { $0.stringValue == path })
        let detail = try #require(labels.first { $0.stringValue == "docs" })
        #expect(title.lineBreakMode == .byTruncatingMiddle)
        #expect(title.frame.width < title.attributedStringValue.size().width)
        #expect(title.frame.maxX < detail.frame.minX)
        let textWidth = detail.alignmentRect(forFrame: detail.frame).width
        #expect(textWidth >= detail.attributedStringValue.size().width)

        let quit = try #require(rows.first { $0.entry.id == "command:quit" })
        cell.configure(row: quit, icon: nil, style: RowStyle(), selected: false)
        #expect(title.lineBreakMode == .byTruncatingTail)
        #expect(detail.isHidden)
    }
}
