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

    @Test func inputColorsFollowTheThemeDuringEditing() throws {
        _ = NSApplication.shared
        let panel = LauncherPanel()
        let input = PanelInput()
        panel.contentView = input
        input.apply(try Theme.parse("""
        [input]
        placeholder = "Search"
        placeholder_color = "#112233"
        cursor_color = "#445566"
        """))
        panel.setContentSize(NSSize(width: 400, height: input.height))
        input.layoutSubtreeIfNeeded()
        panel.makeFirstResponder(input.field)
        input.updateCursor()
        let editor = try #require(input.field.currentEditor() as? NSTextView)
        let placeholder = try #require(input.field.placeholderAttributedString)
        #expect(placeholder.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor == NSColor(RGB(hex: "#112233")!))
        #expect(editor.insertionPointColor == NSColor(RGB(hex: "#445566")!))

        editor.string = "mini"
        let theme = try Theme.parse("""
        [input]
        placeholder = "Search"
        text_color = "#ABCDEF"
        [results]
        secondary_color = "#123456"
        """)
        input.apply(theme)
        #expect(editor.string == "mini")
        #expect(editor.insertionPointColor == NSColor(theme.input.textColor))
        let updated = try #require(input.field.placeholderAttributedString)
        #expect(updated.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor == NSColor(theme.results.secondaryColor))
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
            PanelPlacement(visible: screen, position: position, beforeRows: 63, margin: margin,
                           rowPitch: 36, rowCount: count)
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
