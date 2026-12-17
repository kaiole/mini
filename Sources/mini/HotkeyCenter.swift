import Carbon
import MiniCore

/// The global shortcut, registered with Carbon's RegisterEventHotKey.
@MainActor
final class HotkeyCenter {
    enum Outcome { case active, heldBySpotlight, refused }

    private(set) var active: Hotkey?
    private var activeKeyCode: UInt16?
    private var registration: EventHotKeyRef?
    var onPress: () -> Void = {}

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        // The center lives as long as the app; the handler is never removed.
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let center = Unmanaged<HotkeyCenter>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated { center.onPress() }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    /// Posted when the user changes keyboard layout, which can move a character to another key.
    static let layoutChanged = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)

    /// Makes hotkey the shortcut, or keeps the one before it.
    func request(_ hotkey: Hotkey) -> Outcome {
        let keyCode = Self.keyCode(for: hotkey)
        if SpotlightShortcut.holds(keyCode: keyCode, modifiers: hotkey.symbolicModifiers) { return .heldBySpotlight }
        if active == hotkey, activeKeyCode == keyCode { return .active }
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: 0x6D69_6E69, id: 1)
        let status = RegisterEventHotKey(UInt32(keyCode), hotkey.carbonModifiers, id, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return .refused }
        if let registration { UnregisterEventHotKey(registration) }
        registration = ref
        active = hotkey
        activeKeyCode = keyCode
        return .active
    }

    /// The numeric keypad's key codes. Where the digits need shift, as on French AZERTY, the keypad
    /// has the only keys that type one unshifted. F18 to F20 lie in the range and are never looked
    /// for by character.
    private static let keypad: ClosedRange<UInt16> = 65...92

    /// The key that types the hotkey's character in the current layout, so that "cmd+z" means Z on
    /// any layout; other keys, and layouts without Unicode key data, use their ANSI position. So does
    /// a character only the keypad types unshifted: "cmd+1" is then the top row's key.
    static func keyCode(for hotkey: Hotkey) -> UInt16 {
        guard let character = hotkey.character,
              let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return hotkey.ansiKeyCode
        }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        let found = data.withUnsafeBytes { buffer -> UInt16? in
            guard let layout = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            for code in UInt16(0)..<128 where !keypad.contains(code) {
                var deadKeys: UInt32 = 0
                var chars = [UniChar](repeating: 0, count: 4)
                var length = 0
                let status = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                            OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, 4, &length, &chars)
                if status == noErr, length > 0, String(utf16CodeUnits: chars, count: length).lowercased() == character {
                    return code
                }
            }
            return nil
        }
        return found ?? hotkey.ansiKeyCode
    }
}

/// Spotlight's own shortcut, as the user's preferences record it.
/// See docs/spec/configuration.md, "What mini can know about its shortcut".
enum SpotlightShortcut {
    static let preferences = Paths.home + "/Library/Preferences/com.apple.symbolichotkeys.plist"

    static var watchedPaths: [String] {
        FileManager.default.fileExists(atPath: preferences) ? [preferences] : [Paths.home + "/Library/Preferences"]
    }

    static func holds(keyCode: UInt16, modifiers: Int) -> Bool {
        let domain = "com.apple.symbolichotkeys" as CFString
        CFPreferencesAppSynchronize(domain)
        let hotkeys = CFPreferencesCopyAppValue("AppleSymbolicHotKeys" as CFString, domain) as? [String: Any]
        guard let entry = hotkeys?["64"] as? [String: Any] else {
            // Not verified: that a missing entry means Spotlight still has the cmd+space it ships with.
            return keyCode == 49 && modifiers == 1 << 20
        }
        guard (entry["enabled"] as? Bool) == true,
              let parameters = (entry["value"] as? [String: Any])?["parameters"] as? [Int],
              parameters.count >= 3 else { return false }
        return parameters[1] == Int(keyCode) && parameters[2] & Hotkey.symbolicModifierMask == modifiers
    }
}
