public struct RGB: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    /// Parses "#RRGGBB".
    public init?(hex: String) {
        let digits = hex.dropFirst()
        guard hex.hasPrefix("#"), digits.count == 6, digits.allSatisfy(\.isHexDigit),
              let value = Int(digits, radix: 16) else { return nil }
        red = Double((value >> 16) & 0xFF) / 255
        green = Double((value >> 8) & 0xFF) / 255
        blue = Double(value & 0xFF) / 255
    }
}

/// The appearance settings of theme.toml.
public struct Theme: Equatable, Sendable {
    public struct Window: Equatable, Sendable {
        public var width = 640.0
        public var cornerRadius = 14.0
        public var borderWidth = 1.0
        public var borderColor = RGB(hex: "#333333")!
        public var background = RGB(hex: "#000000")!
        public var opacity = 0.98
        public var blur = false
        public var shadow = true
        public var padding = 8.0
    }

    public struct Input: Equatable, Sendable {
        public var font = "system"
        public var fontSize = 24.0
        public var textColor = RGB(hex: "#CCCCCC")!
        public var placeholder = ""
        public var height = 44.0
        public var showIcon = false
    }

    public struct Results: Equatable, Sendable {
        public var font = "system"
        public var fontSize = 16.0
        public var textColor = RGB(hex: "#AAAAAA")!
        public var secondaryColor = RGB(hex: "#777777")!
        public var rowHeight = 34.0
        public var iconSize = 24.0
        public var showIcons = true
        public var showCategory = false
        public var spacing = 2.0
    }

    public struct Selection: Equatable, Sendable {
        public var background = RGB(hex: "#191919")!
        public var textColor = RGB(hex: "#FFFFFF")!
        public var cornerRadius = 8.0
    }

    public var window = Window()
    public var input = Input()
    public var results = Results()
    public var selection = Selection()

    public init() {}

    public static func parse(_ text: String) throws(ConfigError) -> Theme {
        let root: TOMLTable
        do { root = try TOML.parse(text) } catch { throw ConfigError(error) }
        let sections = try Section.top(root, known: ["window", "input", "results", "selection"])
        var theme = Theme()

        if let s = sections["window"] {
            try s.only(["width", "corner_radius", "border_width", "border_color", "background",
                        "opacity", "blur", "shadow", "padding"])
            theme.window.width = try s.positive("width") ?? theme.window.width
            theme.window.cornerRadius = try s.nonNegative("corner_radius") ?? theme.window.cornerRadius
            theme.window.borderWidth = try s.nonNegative("border_width") ?? theme.window.borderWidth
            theme.window.borderColor = try s.color("border_color") ?? theme.window.borderColor
            theme.window.background = try s.color("background") ?? theme.window.background
            if let opacity = try s.number("opacity") {
                guard (0...1).contains(opacity) else { throw s.fail("opacity", "must be from 0 through 1") }
                theme.window.opacity = opacity
            }
            theme.window.blur = try s.bool("blur") ?? theme.window.blur
            theme.window.shadow = try s.bool("shadow") ?? theme.window.shadow
            theme.window.padding = try s.nonNegative("padding") ?? theme.window.padding
        }
        if let s = sections["input"] {
            try s.only(["font", "font_size", "text_color", "placeholder", "height", "show_icon"])
            theme.input.font = try s.font("font") ?? theme.input.font
            theme.input.fontSize = try s.positive("font_size") ?? theme.input.fontSize
            theme.input.textColor = try s.color("text_color") ?? theme.input.textColor
            theme.input.placeholder = try s.string("placeholder") ?? theme.input.placeholder
            theme.input.height = try s.positive("height") ?? theme.input.height
            theme.input.showIcon = try s.bool("show_icon") ?? theme.input.showIcon
        }
        if let s = sections["results"] {
            try s.only(["font", "font_size", "text_color", "secondary_color", "row_height", "icon_size",
                        "show_icons", "show_category", "spacing"])
            theme.results.font = try s.font("font") ?? theme.results.font
            theme.results.fontSize = try s.positive("font_size") ?? theme.results.fontSize
            theme.results.textColor = try s.color("text_color") ?? theme.results.textColor
            theme.results.secondaryColor = try s.color("secondary_color") ?? theme.results.secondaryColor
            theme.results.rowHeight = try s.positive("row_height") ?? theme.results.rowHeight
            theme.results.iconSize = try s.positive("icon_size") ?? theme.results.iconSize
            theme.results.showIcons = try s.bool("show_icons") ?? theme.results.showIcons
            theme.results.showCategory = try s.bool("show_category") ?? theme.results.showCategory
            theme.results.spacing = try s.nonNegative("spacing") ?? theme.results.spacing
        }
        if let s = sections["selection"] {
            try s.only(["background", "text_color", "corner_radius"])
            theme.selection.background = try s.color("background") ?? theme.selection.background
            theme.selection.textColor = try s.color("text_color") ?? theme.selection.textColor
            theme.selection.cornerRadius = try s.nonNegative("corner_radius") ?? theme.selection.cornerRadius
        }
        return theme
    }
}

private extension Section {
    func positive(_ key: String) throws(ConfigError) -> Double? {
        guard let n = try number(key) else { return nil }
        guard n > 0 else { throw fail(key, "must be greater than 0") }
        return n
    }

    func nonNegative(_ key: String) throws(ConfigError) -> Double? {
        guard let n = try number(key) else { return nil }
        guard n >= 0 else { throw fail(key, "must not be negative") }
        return n
    }

    func color(_ key: String) throws(ConfigError) -> RGB? {
        guard let text = try string(key) else { return nil }
        guard let color = RGB(hex: text) else { throw fail(key, "must be a color written \"#RRGGBB\"") }
        return color
    }

    func font(_ key: String) throws(ConfigError) -> String? {
        guard let name = try string(key) else { return nil }
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { throw fail(key, "must name a font or be \"system\"") }
        return name
    }
}
