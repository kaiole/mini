import AppKit
import MiniCore
import Testing
@testable import mini

@MainActor
@Suite struct ResultCellTests {
    @Test func paddingAndIconSpacingDoNotShiftWithSelection() throws {
        let catalog = Catalog(applications: [], panes: [], config: Config(), caffeineOn: false)
        let rows = ResultRow.rows(for: catalog.entries, showCategory: true)
        let result = try #require(rows.first { $0.entry.id == "command:quit" })
        let detail = try #require(result.detail)
        let rowView = SelectionRowView()
        let cell = ResultCell()
        cell.frame = NSRect(x: 0, y: 0, width: 400, height: 40)
        rowView.addSubview(cell)
        var style = RowStyle(text: .red, secondary: .blue, selectedText: .green, iconSize: 20,
                             selectedSecondary: .yellow, selectionBorderWidth: 3, padding: 17, iconSpacing: 6)
        let icon = NSImage(systemSymbolName: "xmark", accessibilityDescription: nil)
        cell.configure(row: result, icon: icon, style: style, selected: false)
        cell.layoutSubtreeIfNeeded()

        let labels = cell.subviews.compactMap { $0 as? NSTextField }
        let title = try #require(labels.first { $0.stringValue == result.entry.title })
        let secondary = try #require(labels.first { $0.stringValue == detail })
        let iconView = try #require(cell.subviews.compactMap { $0 as? NSImageView }.first)
        #expect(iconView.frame.minX == style.padding)
        #expect(title.frame.minX == iconView.frame.maxX + style.iconSpacing)
        #expect(secondary.frame.maxX == cell.bounds.maxX - style.padding)
        #expect(title.textColor == style.text)
        #expect(secondary.textColor == style.secondary)
        #expect(iconView.contentTintColor == style.text)

        let titleFrame = title.frame
        let secondaryFrame = secondary.frame
        rowView.isSelected = true
        cell.layoutSubtreeIfNeeded()
        #expect(title.frame == titleFrame)
        #expect(secondary.frame == secondaryFrame)
        #expect(title.textColor == style.selectedText)
        #expect(secondary.textColor == style.selectedSecondary)
        #expect(iconView.contentTintColor == style.selectedText)
        rowView.isSelected = false
        #expect(secondary.textColor == style.secondary)

        style.showIcons = false
        cell.configure(row: result, icon: icon, style: style, selected: false)
        cell.layoutSubtreeIfNeeded()
        #expect(iconView.isHidden)
        #expect(title.frame.minX == style.padding)
        #expect(secondary.frame == secondaryFrame)
    }

    @Test func rowHeightBudgetsOnlyTheBorderAndIconThatFit() {
        let style = RowStyle(iconSize: 1200, selectionBorderWidth: 500, padding: 510)
        #expect(style.iconSize(for: 600) == 200)
        #expect(style.borderWidth(for: 600) == 100)
        #expect(style.minimumHeight(for: 600, textHeight: 20) == 404)
    }

    @Test func oversizedPaddingLeavesRoomForTitleAndDetail() throws {
        let catalog = Catalog(applications: [], panes: [], config: Config(), caffeineOn: false)
        let rows = ResultRow.rows(for: catalog.entries, showCategory: true)
        let result = try #require(rows.first { $0.entry.id == "command:quit" })
        let cell = ResultCell()
        let style = RowStyle(showIcons: false, selectionBorderWidth: 17, padding: 337)
        cell.configure(row: result, icon: nil, style: style, selected: true)
        let labels = cell.subviews.compactMap { $0 as? NSTextField }
        let title = try #require(labels.first { $0.stringValue == result.entry.title })
        let detail = try #require(labels.first { $0.stringValue == result.detail })
        cell.frame = NSRect(x: 0, y: 0, width: 622, height: 70)
        cell.layoutSubtreeIfNeeded()
        #expect(title.frame.width >= 32)
        #expect(detail.frame.width > 0)
        #expect(detail.frame.minX > title.frame.maxX)
        cell.setFrameSize(NSSize(width: 52, height: 70))
        cell.layoutSubtreeIfNeeded()
        #expect(title.frame.minX == style.inset(for: 52))
        #expect(title.frame.width > 0)
        #expect(detail.frame.width > 0)
    }

    @Test func narrowRowsStillShowDistinctOneLetterKeys() throws {
        let config = try Config.parse("[folders]\na = \"~/D\"\nb = \"~/D\"")
        let catalog = Catalog(applications: [], panes: [], config: config, caffeineOn: false)
        let folders = catalog.entries.filter { $0.title == "~/D" }
        let rows = ResultRow.rows(for: folders, showCategory: false)
        try #require(rows.count == 2)
        let cell = ResultCell()
        cell.frame = NSRect(x: 0, y: 0, width: 92, height: 36)
        for row in rows {
            cell.configure(row: row, icon: nil, style: RowStyle(), selected: true)
            cell.layoutSubtreeIfNeeded()
            let labels = cell.subviews.compactMap { $0 as? NSTextField }
            let key = try #require(labels.first { $0.stringValue == row.detail })
            #expect(key.alignmentRect(forFrame: key.frame).width >= key.attributedStringValue.size().width)
        }
    }

    @Test func selectionBorderStaysInsideTheRoundedRow() throws {
        let row = SelectionRowView(frame: NSRect(x: 0, y: 0, width: 32, height: 24))
        row.style = RowStyle(selectionFill: .white, selectionRadius: 6, rowHeight: 20,
                             selectionBorderWidth: 3, selectionBorderColor: .black)
        let context = try #require(CGContext(data: nil, width: 32, height: 24, bitsPerComponent: 8,
                                             bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        row.drawSelection(in: row.bounds)
        NSGraphicsContext.restoreGraphicsState()
        let bitmap = NSBitmapImageRep(cgImage: try #require(context.makeImage()))
        #expect(bitmap.colorAt(x: 16, y: 0)?.alphaComponent == 0)
        #expect(bitmap.colorAt(x: 0, y: 2)?.alphaComponent == 0)
        #expect(bitmap.colorAt(x: 0, y: 12)?.redComponent == 0)
        #expect(bitmap.colorAt(x: 0, y: 12)?.alphaComponent == 1)
        #expect(bitmap.colorAt(x: 3, y: 12)?.redComponent == 1)
    }

    @Test func colorAlphaMultipliesOpacity() throws {
        let color = try #require(RGB(hex: "#C0804080"))
        #expect(abs(NSColor(color).alphaComponent - 128.0 / 255) < 0.000_001)
        #expect(abs(NSColor(color, alpha: 0.5).alphaComponent - 64.0 / 255) < 0.000_001)
    }

    @Test func fontWeightKeepsNamedFamilyAndStyle() {
        #expect(NSFont.named("HelveticaNeue-Italic", size: 20).fontName == "HelveticaNeue-Italic")
        let weighted = NSFont.named("HelveticaNeue-Italic", size: 20, weight: .bold)
        #expect(weighted.fontName == "HelveticaNeue-BoldItalic")
        #expect(weighted.pointSize == 20)
        #expect(NSFont.named("HelveticaNeue", size: 20, weight: .semibold).familyName == weighted.familyName)
    }

    @Test func missingFaceUsesTheRequestedSystemWeight() {
        let weighted = NSFont.systemFont(ofSize: 20, weight: .semibold)
        #expect(NSFont.named("system", size: 20, weight: .semibold) == weighted)
        #expect(NSFont.named("__mini_missing_font__", size: 20, weight: .semibold) == weighted)
    }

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

    @Test func narrowRowsKeepTheDifferenceBetweenParentFoldersWithoutIcons() throws {
        let prefix = "/Projects/" + String(repeating: "W", count: 30)
        let catalog = Catalog(folderPaths: ["\(prefix)/A/Atlas", "\(prefix)/B/Atlas"])
        let rows = ResultRow.rows(for: catalog.entries, showCategory: false)
        try #require(rows.count == 2)
        let cell = ResultCell()
        for (row, letter) in zip(rows, ["A", "B"]) {
            cell.frame = NSRect(x: 0, y: 0, width: 180, height: 36)
            cell.configure(row: row, icon: nil, style: RowStyle(showIcons: false), selected: false)
            cell.layoutSubtreeIfNeeded()
            let labels = cell.subviews.compactMap { $0 as? NSTextField }
            let detail = try #require(labels.first { $0.stringValue != "Atlas" })
            #expect(detail.stringValue == "…" + letter)
            #expect(detail.frame.width >= detail.attributedStringValue.size().width)
            cell.setFrameSize(NSSize(width: 1000, height: 36))
            cell.layoutSubtreeIfNeeded()
            #expect(detail.stringValue == prefix + "/" + letter)
        }
    }

    @Test func narrowRowsDistinguishAppsAndFoldersInEachOfTwoLongParents() throws {
        let prefix = "/Projects/" + String(repeating: "W", count: 30)
        let paths = ["\(prefix)/A/Atlas", "\(prefix)/B/Atlas"]
        let apps = paths.map { AppRecord(path: $0 + ".app", name: "Atlas") }
        var catalog = Catalog(applications: apps, panes: [], config: Config(), caffeineOn: false)
        catalog.append(Catalog(folderPaths: paths))
        let rows = ResultRow.rows(for: catalog.entries.filter { $0.title == "Atlas" }, showCategory: false)
        let cell = ResultCell()
        cell.frame = NSRect(x: 0, y: 0, width: 130, height: 36)
        var labels = Set<String>()
        for row in rows {
            cell.configure(row: row, icon: nil, style: RowStyle(showIcons: false), selected: false)
            cell.layoutSubtreeIfNeeded()
            let fields = cell.subviews.compactMap { $0 as? NSTextField }
            let detail = try #require(fields.first { $0.stringValue != "Atlas" })
            #expect(detail.frame.width >= detail.attributedStringValue.size().width)
            labels.insert(detail.stringValue)
        }
        #expect(labels == ["A · …A", "A · …B", "F · …A", "F · …B"])
    }

    @Test func longDiscoveredFolderNamesKeepTheEndVisible() throws {
        let prefix = "/Projects/" + String(repeating: "W", count: 30)
        let catalog = Catalog(folderPaths: [prefix + "A", prefix + "B"])
        let cell = ResultCell()
        cell.frame = NSRect(x: 0, y: 0, width: 180, height: 36)
        for row in ResultRow.rows(for: catalog.entries, showCategory: false) {
            cell.configure(row: row, icon: nil, style: RowStyle(showIcons: false), selected: false)
            cell.layoutSubtreeIfNeeded()
            let labels = cell.subviews.compactMap { $0 as? NSTextField }
            let title = try #require(labels.first { $0.stringValue == row.entry.title })
            #expect(title.frame.width < title.attributedStringValue.size().width)
            #expect(title.lineBreakMode == .byTruncatingMiddle)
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
