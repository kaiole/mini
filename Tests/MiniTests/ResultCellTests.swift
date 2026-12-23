import AppKit
import Testing
@testable import mini

@MainActor
@Suite struct ResultCellTests {
    @Test func shortFolderPathFitsWithoutTruncation() throws {
        let row = ResultCell()
        row.frame = NSRect(x: 0, y: 0, width: 624, height: 36)
        let path = "~/Downloads"
        row.configure(title: "dl", detail: path, icon: nil, tintsIcon: false, style: RowStyle(), selected: true)
        row.layoutSubtreeIfNeeded()

        let labels = row.subviews.compactMap { $0 as? NSTextField }
        let detail = try #require(labels.first { $0.stringValue == path })
        let textWidth = detail.alignmentRect(forFrame: detail.frame).width
        #expect(textWidth >= detail.attributedStringValue.size().width)
    }
}
