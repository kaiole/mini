import AppKit
import MiniCore
import Testing
@testable import mini

@MainActor
@Suite struct ResultCellTests {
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
