public struct RGB: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init?(hex: String) {
        let digits = hex.dropFirst()
        let count = digits.count
        guard hex.hasPrefix("#"), count == 6 || count == 8, digits.allSatisfy(\.isHexDigit),
              let value = UInt32(digits, radix: 16) else { return nil }
        let rgba = count == 8 ? value : (value << 8) | 0xFF
        red = Double((rgba >> 24) & 0xFF) / 255
        green = Double((rgba >> 16) & 0xFF) / 255
        blue = Double((rgba >> 8) & 0xFF) / 255
        alpha = Double(rgba & 0xFF) / 255
    }
}

/// The appearance settings of theme.toml.
public struct Theme: Equatable, Sendable {
    public enum FontWeight: String, Sendable {
        case light, regular, medium, semibold, bold
    }

    public enum Scrollbar: String, Sendable {
        case system, light, dark, hidden
    }

    public struct Window: Equatable, Sendable {
        public var width = 640.0
        public var position = 0.2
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
        public var fontWeight: FontWeight?
        public var fontSize = 24.0
        public var textColor = RGB(hex: "#CCCCCC")!
        public var placeholder = ""
        public var placeholderColor: RGB?
        public var height = 44.0
        public var showIcon = false
        public var prompt = ""
        public var promptColor: RGB?
        public var promptSpacing = 10.0
        public var cursorColor: RGB?
        public var background = RGB(hex: "#00000000")!
        public var borderWidth = 0.0
        public var borderColor = RGB(hex: "#333333")!
        public var cornerRadius = 0.0
        public var padding = 0.0
        public var marginBottom = 0.0
    }

    public struct Results: Equatable, Sendable {
        public var font = "system"
        public var fontWeight: FontWeight?
        public var fontSize = 16.0
        public var textColor = RGB(hex: "#AAAAAA")!
        public var secondaryColor = RGB(hex: "#777777")!
        public var rowHeight = 34.0
        public var iconSize = 24.0
        public var showIcons = true
        public var showCategory = false
        public var scrollbar = Scrollbar.system
        public var spacing = 2.0
        public var padding = 10.0
        public var iconSpacing = 10.0
    }

    public struct Selection: Equatable, Sendable {
        public var background = RGB(hex: "#191919")!
        public var textColor = RGB(hex: "#FFFFFF")!
        public var secondaryColor: RGB?
        public var cornerRadius = 8.0
        public var borderWidth = 0.0
        public var borderColor = RGB(hex: "#333333")!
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
            try s.only(["width", "position", "corner_radius", "border_width", "border_color", "background",
                        "opacity", "blur", "shadow", "padding"])
            theme.window.width = try s.positive("width") ?? theme.window.width
            theme.window.position = try s.fraction("position") ?? theme.window.position
            theme.window.cornerRadius = try s.nonNegative("corner_radius") ?? theme.window.cornerRadius
            theme.window.borderWidth = try s.nonNegative("border_width") ?? theme.window.borderWidth
            theme.window.borderColor = try s.color("border_color") ?? theme.window.borderColor
            if let background = try s.colorLiteral("background") {
                theme.window.background = background.value
                if background.hasAlpha { theme.window.opacity = 1 }
            }
            theme.window.opacity = try s.fraction("opacity") ?? theme.window.opacity
            theme.window.blur = try s.bool("blur") ?? theme.window.blur
            theme.window.shadow = try s.bool("shadow") ?? theme.window.shadow
            theme.window.padding = try s.nonNegative("padding") ?? theme.window.padding
        }
        if let s = sections["input"] {
            try s.only(["font", "font_weight", "font_size", "text_color", "placeholder", "placeholder_color",
                        "height", "show_icon", "prompt", "prompt_color", "prompt_spacing", "cursor_color",
                        "background", "border_width", "border_color", "corner_radius", "padding", "margin_bottom"])
            theme.input.font = try s.font("font") ?? theme.input.font
            theme.input.fontWeight = try s.fontWeight("font_weight")
            theme.input.fontSize = try s.positive("font_size") ?? theme.input.fontSize
            theme.input.textColor = try s.color("text_color") ?? theme.input.textColor
            theme.input.placeholder = try s.string("placeholder") ?? theme.input.placeholder
            theme.input.placeholderColor = try s.color("placeholder_color")
            theme.input.height = try s.positive("height") ?? theme.input.height
            theme.input.showIcon = try s.bool("show_icon") ?? theme.input.showIcon
            theme.input.prompt = try s.singleLine("prompt") ?? theme.input.prompt
            theme.input.promptColor = try s.color("prompt_color")
            theme.input.promptSpacing = try s.nonNegative("prompt_spacing") ?? theme.input.promptSpacing
            theme.input.cursorColor = try s.color("cursor_color")
            theme.input.background = try s.color("background") ?? theme.input.background
            theme.input.borderWidth = try s.nonNegative("border_width") ?? theme.input.borderWidth
            theme.input.borderColor = try s.color("border_color") ?? theme.input.borderColor
            theme.input.cornerRadius = try s.nonNegative("corner_radius") ?? theme.input.cornerRadius
            theme.input.padding = try s.nonNegative("padding") ?? theme.input.padding
            theme.input.marginBottom = try s.nonNegative("margin_bottom") ?? theme.input.marginBottom
        }
        if let s = sections["results"] {
            try s.only(["font", "font_weight", "font_size", "text_color", "secondary_color", "row_height", "icon_size",
                        "show_icons", "show_category", "scrollbar", "spacing", "padding", "icon_spacing"])
            theme.results.font = try s.font("font") ?? theme.results.font
            theme.results.fontWeight = try s.fontWeight("font_weight")
            theme.results.fontSize = try s.positive("font_size") ?? theme.results.fontSize
            theme.results.textColor = try s.color("text_color") ?? theme.results.textColor
            theme.results.secondaryColor = try s.color("secondary_color") ?? theme.results.secondaryColor
            theme.results.rowHeight = try s.positive("row_height") ?? theme.results.rowHeight
            theme.results.iconSize = try s.positive("icon_size") ?? theme.results.iconSize
            theme.results.showIcons = try s.bool("show_icons") ?? theme.results.showIcons
            theme.results.showCategory = try s.bool("show_category") ?? theme.results.showCategory
            if let value = try s.string("scrollbar") {
                guard let scrollbar = Scrollbar(rawValue: value) else {
                    throw s.fail("scrollbar", #"must be "system", "light", "dark" or "hidden""#)
                }
                theme.results.scrollbar = scrollbar
            }
            theme.results.spacing = try s.nonNegative("spacing") ?? theme.results.spacing
            theme.results.padding = try s.nonNegative("padding") ?? theme.results.padding
            theme.results.iconSpacing = try s.nonNegative("icon_spacing") ?? theme.results.iconSpacing
        }
        if let s = sections["selection"] {
            try s.only(["background", "text_color", "secondary_color", "corner_radius", "border_width", "border_color"])
            theme.selection.background = try s.color("background") ?? theme.selection.background
            theme.selection.textColor = try s.color("text_color") ?? theme.selection.textColor
            theme.selection.secondaryColor = try s.color("secondary_color")
            theme.selection.cornerRadius = try s.nonNegative("corner_radius") ?? theme.selection.cornerRadius
            theme.selection.borderWidth = try s.nonNegative("border_width") ?? theme.selection.borderWidth
            theme.selection.borderColor = try s.color("border_color") ?? theme.selection.borderColor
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

    func fraction(_ key: String) throws(ConfigError) -> Double? {
        guard let n = try number(key) else { return nil }
        guard (0...1).contains(n) else { throw fail(key, "must be from 0 through 1") }
        return n
    }

    func color(_ key: String) throws(ConfigError) -> RGB? {
        try colorLiteral(key)?.value
    }

    func colorLiteral(_ key: String) throws(ConfigError) -> (value: RGB, hasAlpha: Bool)? {
        guard let text = try string(key) else { return nil }
        guard let color = RGB(hex: text) else {
            throw fail(key, "must be a color written \"#RRGGBB\" or \"#RRGGBBAA\"")
        }
        return (color, text.count == 9)
    }

    func singleLine(_ key: String) throws(ConfigError) -> String? {
        guard let text = try string(key) else { return nil }
        guard !text.contains(where: \.isNewline) else { throw fail(key, "must be a single line") }
        return text
    }

    func fontWeight(_ key: String) throws(ConfigError) -> Theme.FontWeight? {
        guard let text = try string(key) else { return nil }
        guard let weight = Theme.FontWeight(rawValue: text) else {
            throw fail(key, "must be \"light\", \"regular\", \"medium\", \"semibold\" or \"bold\"")
        }
        return weight
    }

    func font(_ key: String) throws(ConfigError) -> String? {
        guard let name = try string(key) else { return nil }
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { throw fail(key, "must name a font or be \"system\"") }
        return name
    }
}
