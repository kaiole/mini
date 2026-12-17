public struct Hotkey: Equatable, Hashable, Sendable, CustomStringConvertible {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let cmd = Modifiers(rawValue: 1)
        public static let opt = Modifiers(rawValue: 2)
        public static let ctrl = Modifiers(rawValue: 4)
        public static let shift = Modifiers(rawValue: 8)
    }

    public let key: String
    public let modifiers: Modifiers

    /// The shortcut Spotlight ships with.
    public static let standard = Hotkey(key: "space", modifiers: .cmd)

    public init(key: String, modifiers: Modifiers) {
        self.key = key
        self.modifiers = modifiers
    }

    /// Parses "cmd+space": one key and one or more of cmd, opt, ctrl and shift.
    public static func parse(_ text: String) -> Hotkey? {
        let parts = text.lowercased().split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        var modifiers: Modifiers = []
        var key: String?
        for part in parts {
            let modifier: Modifiers? = switch part {
            case "cmd": .cmd
            case "opt": .opt
            case "ctrl": .ctrl
            case "shift": .shift
            default: nil
            }
            if let modifier {
                if modifiers.contains(modifier) { return nil }
                modifiers.insert(modifier)
            } else {
                guard key == nil, ansiKeyCodes[part] != nil else { return nil }
                key = part
            }
        }
        guard let key, !modifiers.isEmpty else { return nil }
        return Hotkey(key: key, modifiers: modifiers)
    }

    public var description: String {
        var parts: [String] = []
        if modifiers.contains(.cmd) { parts.append("cmd") }
        if modifiers.contains(.opt) { parts.append("opt") }
        if modifiers.contains(.ctrl) { parts.append("ctrl") }
        if modifiers.contains(.shift) { parts.append("shift") }
        return (parts + [key]).joined(separator: "+")
    }

    /// The character the key types, for keys whose position depends on the keyboard layout.
    public var character: String? { key.count == 1 ? key : nil }

    /// The key's virtual key code on an ANSI keyboard.
    public var ansiKeyCode: UInt16 { Hotkey.ansiKeyCodes[key]! }

    /// Modifiers as Carbon's RegisterEventHotKey takes them.
    public var carbonModifiers: UInt32 {
        var flags: UInt32 = 0
        if modifiers.contains(.cmd) { flags |= 0x100 }
        if modifiers.contains(.shift) { flags |= 0x200 }
        if modifiers.contains(.opt) { flags |= 0x800 }
        if modifiers.contains(.ctrl) { flags |= 0x1000 }
        return flags
    }

    /// Modifiers as com.apple.symbolichotkeys stores them, which are NSEvent's modifier flags.
    public var symbolicModifiers: Int {
        var flags = 0
        if modifiers.contains(.shift) { flags |= 1 << 17 }
        if modifiers.contains(.ctrl) { flags |= 1 << 18 }
        if modifiers.contains(.opt) { flags |= 1 << 19 }
        if modifiers.contains(.cmd) { flags |= 1 << 20 }
        return flags
    }

    public static let symbolicModifierMask = 0xF << 17

    static let ansiKeyCodes: [String: UInt16] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
        "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
        "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26,
        "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35,
        "return": 36, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43,
        "/": 44, "n": 45, "m": 46, ".": 47, "tab": 48, "space": 49, "\u{60}": 50,
        "delete": 51, "escape": 53,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100,
        "f9": 101, "f10": 109, "f11": 103, "f12": 111, "f13": 105, "f14": 107, "f15": 113,
        "f16": 106, "f17": 64, "f18": 79, "f19": 80, "f20": 90,
        "home": 115, "pageup": 116, "forwarddelete": 117, "end": 119, "pagedown": 121,
        "left": 123, "right": 124, "down": 125, "up": 126,
    ]
}
