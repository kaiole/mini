import Testing
@testable import MiniCore

@Suite struct ThemeTests {
    @Test func defaultsAndUnspecifiedOverrides() throws {
        let theme = try Theme.parse("""
            [input]
            font = "Menlo"
            text_color = "#A0B0C0"

            [results]
            secondary_color = "#112233"
            """)
        #expect(theme.window.position == 0.2)
        #expect(theme.window.opacity == 0.98)
        #expect(theme.input.fontWeight == nil)
        #expect(theme.input.prompt.isEmpty)
        #expect(theme.input.promptSpacing == 10)
        #expect(theme.input.placeholderColor == nil)
        #expect(theme.input.promptColor == nil)
        #expect(theme.input.cursorColor == nil)
        #expect(theme.input.background.alpha == 0)
        #expect(theme.input.borderWidth == 0)
        #expect(theme.input.borderColor == RGB(hex: "#333333"))
        #expect(theme.input.cornerRadius == 0)
        #expect(theme.input.padding == 0)
        #expect(theme.input.marginBottom == 0)
        #expect(theme.results.fontWeight == nil)
        #expect(theme.results.scrollbar == .system)
        #expect(theme.results.padding == 10)
        #expect(theme.results.iconSpacing == 10)
        #expect(theme.selection.secondaryColor == nil)
        #expect(theme.selection.borderWidth == 0)
        #expect(theme.selection.borderColor == RGB(hex: "#333333"))
    }

    @Test func readsAppearanceOverrides() throws {
        let theme = try Theme.parse("""
            [window]
            position = 0.35

            [input]
            font_weight = "light"
            placeholder_color = "#A1B2C3"
            prompt = "❯ "
            prompt_color = "#12345678"
            prompt_spacing = 3.5
            cursor_color = "#112233"
            background = "#445566c0"
            border_width = 2
            border_color = "#556677"
            corner_radius = 3
            padding = 4
            margin_bottom = 5

            [results]
            font_weight = "semibold"
            padding = 7
            icon_spacing = 8

            [selection]
            secondary_color = "#AABBCC80"
            border_width = 1.5
            border_color = "#ABABAB"
            """)
        #expect(theme.window.position == 0.35)
        #expect(theme.input.fontWeight == .light)
        #expect(theme.input.placeholderColor == RGB(hex: "#A1B2C3"))
        #expect(theme.input.prompt == "❯ ")
        #expect(theme.input.promptColor == RGB(hex: "#12345678"))
        #expect(theme.input.promptSpacing == 3.5)
        #expect(theme.input.cursorColor == RGB(hex: "#112233"))
        #expect(theme.input.background == RGB(hex: "#445566c0"))
        #expect(theme.input.borderWidth == 2)
        #expect(theme.input.borderColor == RGB(hex: "#556677"))
        #expect(theme.input.cornerRadius == 3)
        #expect(theme.input.padding == 4)
        #expect(theme.input.marginBottom == 5)
        #expect(theme.results.fontWeight == .semibold)
        #expect(theme.results.padding == 7)
        #expect(theme.results.iconSpacing == 8)
        #expect(theme.selection.secondaryColor == RGB(hex: "#AABBCC80"))
        #expect(theme.selection.borderWidth == 1.5)
        #expect(theme.selection.borderColor == RGB(hex: "#ABABAB"))
    }

    @Test func readsColorChannelsAndOptionalAlpha() throws {
        let rgb = try #require(RGB(hex: "#1234aB"))
        let rgba = try #require(RGB(hex: "#1234aB80"))
        #expect(rgb.red == 0x12 / 255.0)
        #expect(rgb.green == 0x34 / 255.0)
        #expect(rgb.blue == 0xAB / 255.0)
        #expect(rgb.alpha == 1)
        #expect(rgba.red == rgb.red)
        #expect(rgba.green == rgb.green)
        #expect(rgba.blue == rgb.blue)
        #expect(rgba.alpha == 0x80 / 255.0)
    }

    @Test func explicitWindowAlphaReplacesDefaultOpacityOnly() throws {
        let rgb = try Theme.parse("[window]\nbackground = \"#123456\"").window
        let rgba = try Theme.parse("[window]\nbackground = \"#12345680\"").window
        let opaqueRGBA = try Theme.parse("[window]\nbackground = \"#123456FF\"").window
        let both = try Theme.parse("[window]\nbackground = \"#12345680\"\nopacity = 0.5").window
        #expect(rgb.opacity == 0.98)
        #expect(rgba.opacity == 1)
        #expect(opaqueRGBA.opacity == 1)
        #expect(both.opacity == 0.5)
        #expect(both.background.alpha == 0x80 / 255.0)
    }

    @Test(arguments: [0, 1])
    func acceptsPositionEndpoints(_ position: Int) throws {
        #expect(try Theme.parse("[window]\nposition = \(position)").window.position == Double(position))
    }

    @Test(arguments: [
        ("window", "position = -0.1", "position"),
        ("window", "position = 1.1", "position"),
        ("window", "position = \"0.2\"", "position"),
        ("input", "font_weight = \"heavy\"", "font_weight"),
        ("results", "font_weight = \"Bold\"", "font_weight"),
        ("results", "font_weight = 600", "font_weight"),
        ("input", #"prompt = "first\nsecond""#, "prompt"),
        ("input", "prompt = '''first\nsecond'''", "prompt"),
        ("input", "placeholder_color = \"#1234567\"", "placeholder_color"),
        ("input", "prompt_color = \"#123456GG\"", "prompt_color"),
        ("input", "cursor_color = 123456", "cursor_color"),
        ("input", "prompt_spacing = -1", "prompt_spacing"),
        ("input", "border_width = -1", "border_width"),
        ("input", "corner_radius = -1", "corner_radius"),
        ("input", "padding = -1", "padding"),
        ("input", "margin_bottom = -1", "margin_bottom"),
        ("results", "scrollbar = \"blue\"", "scrollbar"),
        ("results", "scrollbar = false", "scrollbar"),
        ("results", "padding = -1", "padding"),
        ("results", "icon_spacing = -1", "icon_spacing"),
        ("selection", "border_width = -1", "border_width"),
    ])
    func rejectsInvalidOverrides(_ example: (String, String, String)) {
        let (section, setting, key) = example
        do {
            _ = try Theme.parse("[\(section)]\n\(setting)")
            Issue.record("Accepted invalid setting: \(setting)")
        } catch {
            #expect(error.key == "\(section).\(key)")
            #expect(error.line == 2)
        }
    }
}
