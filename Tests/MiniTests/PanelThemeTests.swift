import AppKit
import MiniCore
import Testing
@testable import mini

@MainActor
@Suite struct PanelThemeTests {
    @Test func promptReplacesTheIconWithoutEditingTheQuery() throws {
        let input = PanelInput()
        let theme = try Theme.parse("""
        [input]
        prompt = "run:"
        prompt_spacing = 7
        padding = 8
        border_width = 2
        background = "#10203080"
        show_icon = true
        """)
        input.apply(theme)
        input.frame = NSRect(x: 0, y: 0, width: 400, height: input.height)
        input.field.stringValue = "mini"
        input.layoutSubtreeIfNeeded()
        let icon = try #require(input.subviews.compactMap { $0 as? NSImageView }.first)
        let prompt = try #require(input.subviews.compactMap { $0 as? NSTextField }.first { $0 !== input.field })
        #expect(icon.isHidden && !prompt.isHidden)
        #expect(prompt.stringValue == "run:")
        #expect(prompt.frame.minX == 10)
        #expect(prompt.alignmentRect(forFrame: prompt.frame).width >= prompt.attributedStringValue.size().width)
        #expect(input.field.frame.minX == prompt.frame.maxX + 7)
        #expect(input.field.frame.maxX == 390)
        #expect(input.layer?.borderWidth == 2)
        let background = try #require(input.layer?.backgroundColor)
        #expect(abs(background.alpha - 128.0 / 255) < 0.001)

        input.apply(try Theme.parse("[input]\nshow_icon = true"))
        input.layoutSubtreeIfNeeded()
        #expect(!icon.isHidden && prompt.isHidden)
        #expect(input.field.frame.minX == 34)
        input.apply(Theme())
        input.layoutSubtreeIfNeeded()
        #expect(icon.isHidden && prompt.isHidden)
        #expect(input.field.frame.width == 400)
        #expect(input.field.stringValue == "mini")
    }

    @Test func placeholderAndCursorFollowTheEditorAcrossThemeChanges() throws {
        _ = NSApplication.shared
        let panel = LauncherPanel()
        let input = PanelInput()
        panel.contentView = input
        input.apply(try Theme.parse("""
        [input]
        font = "Menlo"
        font_weight = "bold"
        font_size = 22
        placeholder = "Search"
        placeholder_color = "#112233"
        cursor_color = "#445566"
        """))
        panel.setContentSize(NSSize(width: 400, height: input.height))
        input.layoutSubtreeIfNeeded()
        panel.makeFirstResponder(input.field)
        input.updateEditor()
        let editor = try #require(input.field.currentEditor() as? NSTextView)
        let labels = input.subviews.compactMap { $0 as? NSTextField }
        let placeholder = try #require(labels.first { $0.stringValue == "Search" })
        #expect(placeholder.textColor == NSColor(RGB(hex: "#112233")!))
        #expect(placeholder.frame == input.field.frame)
        #expect(placeholder.font == editor.font)
        #expect(placeholder.frame.height >= placeholder.intrinsicContentSize.height)
        #expect(input.field.accessibilityPlaceholderValue() == "Search")
        #expect(!placeholder.isAccessibilityElement())
        #expect(editor.insertionPointColor == NSColor(RGB(hex: "#445566")!))

        editor.setMarkedText("や", selectedRange: NSRange(location: 1, length: 0), replacementRange: editor.selectedRange())
        #expect(placeholder.isHidden)
        editor.insertText("mini", replacementRange: editor.markedRange())
        #expect(placeholder.isHidden)
        let theme = try Theme.parse("""
        [input]
        font = "Georgia"
        font_size = 31
        placeholder = "Search"
        text_color = "#ABCDEF"
        [results]
        secondary_color = "#123456"
        """)
        input.apply(theme)
        #expect(editor.string == "mini")
        #expect(editor.insertionPointColor == NSColor(theme.input.textColor))
        editor.selectAll(nil)
        editor.deleteBackward(nil)
        input.layoutSubtreeIfNeeded()
        #expect(!placeholder.isHidden)
        #expect(placeholder.textColor == NSColor(theme.results.secondaryColor))
        #expect(placeholder.font == editor.font)
        #expect(placeholder.frame == input.field.frame)
        #expect(placeholder.frame.midY == input.bounds.midY)
    }

    @Test func oversizedInputChromeLeavesSpaceForTheQueryAndResults() throws {
        let input = PanelInput()
        input.apply(try Theme.parse("""
        [input]
        padding = 320
        border_width = 500
        prompt = "❯"
        """))
        input.frame = NSRect(x: 0, y: 0, width: 622, height: input.height)
        input.layoutSubtreeIfNeeded()
        #expect(input.field.frame.width >= 24)
        #expect(input.height < 100)
        let border = try #require(input.layer?.borderWidth)
        #expect(border <= input.field.frame.minY)
        #expect(input.field.frame.maxX <= input.bounds.maxX - border)

        input.apply(try Theme.parse("[input]\nheight = 870\nborder_width = 500"))
        let screen = NSRect(x: 0, y: 0, width: 1200, height: 900)
        for pitch: CGFloat in [36, 500] {
            let placement = PanelPlacement(visible: screen, position: 0.2, fixedHeight: 18,
                                           input: input.minimumHeight...input.height, margin: 0, hasMessage: false,
                                           rowHeight: 34...(pitch - 2), spacing: 2, rowCount: 6)
            #expect(placement.visibleRows == 1)
            #expect(placement.inputHeight + 19 + pitch <= placement.top)
        }
        let noRoom = PanelPlacement(visible: screen, position: 1, fixedHeight: 18,
                                    input: 32...44, margin: 600, hasMessage: false,
                                    rowHeight: 950...950, spacing: 2, rowCount: 6)
        #expect(noRoom.top == 62)
        #expect(noRoom.visibleRows == 0)
        #expect(noRoom.inputHeight == 44)
    }

    @Test func oversizedWindowAndRowSettingsLeaveAVisibleSelection() {
        let screen = NSRect(x: 0, y: 0, width: 1200, height: 900)
        var window = Theme().window
        window.width = 290
        window.padding = 150
        window.borderWidth = 100
        let inset = PanelPlacement.inset(for: window, visible: screen)
        #expect(window.width - 2 * inset >= 150)
        let fixed = 2 * inset + 40
        for height: CGFloat in [34, 1200] {
            let placement = PanelPlacement(visible: screen, position: 1, fixedHeight: fixed,
                                           input: 32...44, margin: 10, hasMessage: true,
                                           rowHeight: 28...height, spacing: 1400, rowCount: 6)
            #expect(placement.visibleRows == 1)
            #expect(placement.inputHeight >= 32)
            #expect(placement.rowPitch >= 28 + placement.spacing)
            let total = fixed + placement.inputHeight + placement.margin + placement.spacing * 1.5 + placement.rowPitch
            #expect(total <= screen.height)
        }
    }

    @Test func rowPitchFitsTheViewportAtTheDisplaysPixelScale() {
        let screen = NSRect(x: 0, y: 0, width: 1200, height: 900)
        for scale: CGFloat in [1, 2] {
            let placement = PanelPlacement(visible: screen, position: 0.2, fixedHeight: 18,
                                           input: 32...44, margin: 0, hasMessage: false,
                                           rowHeight: 28...36.7, spacing: 3.5, rowCount: 6, scale: scale)
            #expect(placement.rowPitch >= 36.7)
            #expect((placement.rowPitch * scale).rounded() == placement.rowPitch * scale)
            #expect(placement.visibleRows == 6)
        }
    }

    @Test func resultsScrollAcrossScrollbarThemeChanges() throws {
        _ = NSApplication.shared
        let panel = LauncherPanel()
        let controller = PanelController(icons: IconCache(), panel: panel)
        let catalog = Catalog(applications: [], panes: [], config: Config(), caffeineOn: false)
        controller.search = { _ in catalog.entries }
        let views = try #require(panel.contentView?.subviews)
        let field = try #require(views.compactMap { $0 as? PanelInput }.first?.field)
        let scroll = try #require(views.compactMap { $0 as? NSScrollView }.first)
        let table = try #require(scroll.documentView as? NSTableView)

        func apply(_ style: String) throws {
            controller.apply(theme: try Theme.parse("[results]\nscrollbar = \"\(style)\""), maxResults: 1)
        }
        try apply("light")
        field.stringValue = "s"
        controller.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        scroll.scrollerStyle = .legacy
        #expect(scroll.scrollerStyle == .overlay)
        #expect(scroll.verticalScroller?.knobStyle == .light)
        try apply("hidden")
        #expect(!scroll.hasVerticalScroller)
        #expect(controller.control(field, textView: NSTextView(), doCommandBy: #selector(NSResponder.moveDown(_:))))
        #expect(table.selectedRow == 1)
        #expect(scroll.contentView.bounds.contains(table.rect(ofRow: 1)))

        try apply("dark")
        #expect(scroll.hasVerticalScroller)
        #expect(scroll.scrollerStyle == .overlay)
        #expect(scroll.verticalScroller?.knobStyle == .dark)
        try apply("system")
        #expect(scroll.scrollerStyle == .legacy)
        #expect(scroll.verticalScroller?.knobStyle == .default)
        #expect(table.selectedRow == 1)
        controller.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        #expect(scroll.contentView.bounds.contains(table.rect(ofRow: 0)))
        scroll.scrollerStyle = .overlay
        #expect(scroll.scrollerStyle == .overlay)
    }

    @Test func messageKeepsTheSelectionInTheSmallerViewport() throws {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.main)
        let panel = LauncherPanel()
        let controller = PanelController(icons: IconCache(), panel: panel)
        var theme = Theme()
        theme.window.position = 1 - 150 / screen.visibleFrame.height
        controller.apply(theme: theme, maxResults: 6)
        let catalog = Catalog(applications: [], panes: [], config: Config(), caffeineOn: false)
        controller.search = { _ in catalog.entries }
        let views = try #require(panel.contentView?.subviews)
        let field = try #require(views.compactMap { $0 as? PanelInput }.first?.field)
        let scroll = try #require(views.compactMap { $0 as? NSScrollView }.first)
        let table = try #require(scroll.documentView as? NSTableView)
        field.stringValue = "s"
        controller.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        table.selectRowIndexes([1], byExtendingSelection: false)
        #expect(scroll.contentSize.height == table.rowHeight * 2)
        controller.showActionError("Folder not found.")
        #expect(scroll.contentSize.height == table.rowHeight)
        #expect(table.selectedRow == 1)
        #expect(scroll.contentView.bounds.contains(table.rect(ofRow: 1)))
    }

    @Test func longPromptLeavesRoomForInput() throws {
        let input = PanelInput()
        input.apply(try Theme.parse("[input]\nprompt = \"a very long prompt\""))
        input.frame = NSRect(x: 0, y: 0, width: 100, height: input.height)
        input.layoutSubtreeIfNeeded()
        #expect(input.field.frame.width == 50)
    }

    @Test func lowPositionKeepsOneResultVisibleWithoutMovingTheInput() {
        let screen = NSRect(x: -1200, y: -920, width: 1200, height: 900)
        func placement(_ count: Int, position: CGFloat, margin: CGFloat = 8) -> PanelPlacement {
            PanelPlacement(visible: screen, position: position, fixedHeight: 18, input: 32...44,
                           margin: margin, hasMessage: false, rowHeight: 28...34, spacing: 2, rowCount: count)
        }
        #expect(placement(6, position: 0).top == screen.maxY)
        #expect(placement(6, position: 0.2).top == screen.maxY - 180)
        #expect(placement(6, position: 0.2).visibleRows == 6)
        let low = placement(6, position: 1)
        #expect(low.visibleRows == 1)
        #expect(low.top == screen.minY + 107)
        #expect(low.top == placement(0, position: 1).top)
        #expect(placement(6, position: 1, margin: 900).visibleRows == 1)
    }
}
