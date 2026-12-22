import Foundation

struct SettingsPane: Sendable {
    static let app = "/System/Applications/System Settings.app"

    let title: String
    let extensionName: String?
    let bundleID: String
    let anchor: String?
    let names: [String]
    let synonyms: [String]
    let iconType: String?

    private init(_ title: String, _ extensionName: String?, _ bundleID: String, anchor: String? = nil,
                 names: [String] = [], synonyms: [String] = [], icon: String? = nil) {
        self.title = title
        self.extensionName = extensionName
        self.bundleID = bundleID
        self.anchor = anchor
        self.names = [title] + names
        self.synonyms = synonyms
        self.iconType = icon
    }

    private func page(_ title: String, _ anchor: String, synonyms: [String] = [], icon: String? = nil) -> SettingsPane {
        SettingsPane(title, extensionName, bundleID, anchor: anchor, synonyms: synonyms, icon: icon)
    }

    private var route: String { bundleID + (anchor.map { "?" + $0 } ?? "") }
    var id: String { "settings:" + route }
    var url: URL { URL(string: "x-apple.systempreferences:" + route)! }

    var path: String {
        guard let extensionName else { return Self.app }
        return "/System/Library/ExtensionKit/Extensions/\(extensionName).appex"
    }

    var isInstalled: Bool {
        Bundle(path: path)?.bundleIdentifier == (extensionName == nil ? "com.apple.systempreferences" : bundleID)
    }

    static func destinations(for hardware: SettingsHardware) -> [SettingsPane] {
        let keyboard = SettingsPane("Keyboard", "KeyboardSettings", "com.apple.Keyboard-Settings.extension",
                                    synonyms: ["dictation", "input sources", "text replacements"])
        let accessibility = SettingsPane("Accessibility", "AccessibilitySettingsExtension",
                                         "com.apple.Accessibility-Settings.extension")
        let privacy = SettingsPane("Privacy & Security", "SecurityPrivacyExtension",
                                   "com.apple.settings.PrivacySecurity.extension",
                                   names: ["privacy"], synonyms: ["permissions"])
        var panes: [SettingsPane] = [
            .init("General", nil, "com.apple.systempreferences.GeneralSettings",
                  icon: "com.apple.settings.section.icon.general"),
            .init("About", "AboutExtension", "com.apple.SystemProfiler.AboutExtension",
                  synonyms: ["macos version", "serial number"]),
            .init("Software Update", "SoftwareUpdateSettingsExtension", "com.apple.Software-Update-Settings.extension",
                  synonyms: ["macos update"]),
            .init("Storage", "Storage", "com.apple.settings.Storage", synonyms: ["disk space", "free space"]),
            .init("AppleCare & Warranty", "CoverageSettings", "com.apple.Coverage-Settings.extension"),
            .init("AirDrop & Continuity", "AirDropHandoffExtension", "com.apple.AirDrop-Handoff-Settings.extension",
                  synonyms: ["handoff"]),
            .init("Login Items & Extensions", "LoginItems", "com.apple.LoginItems-Settings.extension",
                  names: ["login items"], synonyms: ["startup apps", "launch at login", "background items"]),
            .init("Language & Region", "Localization", "com.apple.Localization-Settings.extension", synonyms: ["locale"]),
            .init("Date & Time", "DateAndTime Extension", "com.apple.Date-Time-Settings.extension",
                  synonyms: ["time zone", "clock"]),
            .init("Sharing", "Sharing", "com.apple.Sharing-Settings.extension",
                  synonyms: ["file sharing", "screen sharing", "remote login"]),
            .init("Time Machine", "TimeMachineSettings", "com.apple.Time-Machine-Settings.extension",
                  synonyms: ["backup", "back up"]),
            .init("Device Management", "ProfilesSettingsExt", "com.apple.Profiles-Settings.extension",
                  synonyms: ["profiles", "mdm"]),
            .init("Startup Disk", "StartupDisk", "com.apple.Startup-Disk-Settings.extension", synonyms: ["boot disk"]),
            .init("Transfer or Reset", "TransferResetExtension", "com.apple.Transfer-Reset-Settings.extension",
                  synonyms: ["migration"]),

            .init("Apple Account", "AppleIDSettings", "com.apple.systempreferences.AppleIDSettings",
                  synonyms: ["apple id", "icloud"]),
            .init("Internet Accounts", "InternetAccountsSettingsExtension",
                  "com.apple.Internet-Accounts-Settings.extension"),
            .init("Users & Groups", "UsersGroups", "com.apple.Users-Groups-Settings.extension"),
            .init("Wallet & Apple Pay", "WalletSettingsExtension", "com.apple.WalletSettingsExtension"),
            .init("Game Center", "GameCenterMacOSSettingsExtension", "com.apple.Game-Center-Settings.extension"),

            .init("Wi-Fi", "Wi-Fi", "com.apple.wifi-settings-extension", names: ["wifi"], synonyms: ["wireless"]),
            .init("Bluetooth", "Bluetooth", "com.apple.BluetoothSettings"),
            .init("Network", "Network", "com.apple.Network-Settings.extension",
                  synonyms: ["ethernet", "dns", "ip address"]),

            .init("Appearance", "Appearance", "com.apple.Appearance-Settings.extension",
                  synonyms: ["dark mode", "light mode", "theme"]),
            .init("Menu Bar", "ControlCenterSettings", "com.apple.ControlCenter-Settings.extension",
                  synonyms: ["control center", "menubar"]),
            .init("Desktop & Dock", "DesktopSettings", "com.apple.Desktop-Settings.extension",
                  synonyms: ["mission control", "stage manager", "hot corners"]),
            .init("Displays", "DisplaysExt", "com.apple.Displays-Settings.extension",
                  synonyms: ["brightness", "resolution", "monitor", "night shift"]),
            .init("Wallpaper", "Wallpaper", "com.apple.Wallpaper-Settings.extension",
                  synonyms: ["desktop background", "screen saver"]),
            .init("Spotlight", "SpotlightPreferenceExtension", "com.apple.Spotlight-Settings.extension"),

            .init("Notifications", "NotificationsSettings", "com.apple.Notifications-Settings.extension",
                  synonyms: ["alerts"]),
            .init("Sound", "Sound", "com.apple.Sound-Settings.extension", synonyms: ["volume", "audio", "speakers"]),
            .init("Focus", "FocusSettingsExtension", "com.apple.Focus-Settings.extension",
                  synonyms: ["do not disturb", "dnd"]),
            .init("Screen Time", "ScreenTimePreferencesExtension", "com.apple.Screen-Time-Settings.extension",
                  synonyms: ["app limits"]),
            .init("Lock Screen Settings", "LockScreen", "com.apple.Lock-Screen-Settings.extension",
                  synonyms: ["sleep", "display timeout"]),

            keyboard,
            keyboard.page("Keyboard Shortcuts", "Shortcuts", synonyms: ["hotkeys", "modifier keys"]),
            .init("Printers & Scanners", "PrinterScannerSettings", "com.apple.Print-Scan-Settings.extension"),

            accessibility,
            accessibility.page("VoiceOver", "AX_VOICEOVER_ENABLED",
                               icon: "com.apple.accessibility-settings.icon.voiceover"),
            accessibility.page("Accessibility Zoom", "AX_FEATURE_ZOOM",
                               icon: "com.apple.accessibility-settings.icon.zoom"),
            accessibility.page("Voice Control", "AX_VOICE_CONTROL_ENABLED",
                               icon: "com.apple.accessibility-settings.icon.voicecontrol"),
            accessibility.page("Motion", "AX_REDUCE_MOTION", synonyms: ["reduce motion"],
                               icon: "com.apple.accessibility-settings.icon.motion"),
            accessibility.page("Pointer Control", "AX_FEATURE_POINTERCONTROL",
                               icon: "com.apple.accessibility-settings.icon.pointercontrol"),
            accessibility.page("Captions", "AX_FEATURE_CAPTIONS", icon: "com.apple.accessibility-settings.icon.captions"),

            privacy,
            privacy.page("Location Services", "Privacy_LocationServices", icon: "com.apple.graphic-icon.location"),
            privacy.page("Camera", "Privacy_Camera", icon: "com.apple.graphic-icon.camera"),
            privacy.page("Microphone", "Privacy_Microphone", icon: "com.apple.graphic-icon.microphone"),
            privacy.page("Bluetooth Permissions", "Privacy_Bluetooth", icon: "com.apple.graphic-icon.bluetooth"),
            privacy.page("Accessibility Permissions", "Privacy_Accessibility",
                         icon: "com.apple.graphic-icon.accessibility"),
            privacy.page("Input Monitoring", "Privacy_ListenEvent", icon: "com.apple.graphic-icon.input-monitoring"),
            privacy.page("Full Disk Access", "Privacy_AllFiles",
                         icon: "com.apple.settings.PrivacySecurity.extension.privacy-allfiles"),
            privacy.page("Files & Folders", "Privacy_FilesAndFolders",
                         icon: "com.apple.settings.PrivacySecurity.extension.privacy-filesandfolders"),
            privacy.page("Screen & System Audio Recording", "Privacy_ScreenCapture",
                         synonyms: ["screen recording", "screen capture", "system audio recording"],
                         icon: "com.apple.graphic-icon.screen-recording"),
            privacy.page("Automation", "Privacy_Automation", icon: "com.apple.graphic-icon.automation"),
            privacy.page("Developer Tools", "Privacy_DevTools", icon: "com.apple.graphic-icon.developer-tools"),
            privacy.page("App Management", "Privacy_AppBundles", icon: "com.apple.graphic-icon.app-installation"),
            privacy.page("Remote Desktop", "Privacy_RemoteDesktop", icon: "com.apple.graphic-icon.remote-desktop"),
            privacy.page("FileVault", "FileVault", synonyms: ["disk encryption"],
                         icon: "com.apple.settings.PrivacySecurity.extension.FileVault"),
            .init("Background Security Improvements", "SecurityImprovementsExtension",
                  "com.apple.SecurityImprovements-Settings.extension"),
        ]
        panes.append(hardware.battery
            ? SettingsPane("Battery", "PowerPreferences", "com.apple.Battery-Settings.extension",
                           synonyms: ["charging", "low power mode", "power"],
                           icon: "com.apple.graphic-icon.battery")
            : SettingsPane("Energy Saver", "PowerPreferences", "com.apple.Battery-Settings.extension", synonyms: ["power"],
                           icon: "com.apple.graphic-icon.energy"))
        switch hardware.login {
        case .touchID:
            panes.append(.init("Touch ID & Password", "Touch ID & Password", "com.apple.Touch-ID-Settings.extension",
                               synonyms: ["fingerprint", "login password"], icon: "com.apple.Touch-ID-Settings.Sidebar-touch-id"))
        case .password:
            panes.append(.init("Login Password", "Touch ID & Password", "com.apple.Touch-ID-Settings.extension",
                               icon: "com.apple.Touch-ID-Settings.Sidebar-password"))
        case nil:
            break
        }
        if hardware.appleSilicon {
            panes.append(accessibility.page("Personal Voice", "AX_FEATURE_PERSONALVOICE",
                                            icon: "com.apple.accessibility-settings.icon.personalvoice"))
        }
        panes.append(SettingsPane(hardware.appleSilicon ? "Apple Intelligence & Siri" : "Siri",
                                  "SiriPreferenceExtension", "com.apple.Siri-Settings.extension",
                                  icon: hardware.appleSilicon ? "com.apple.graphic-icon.intelligence" : nil))
        if hardware.mouse {
            panes.append(.init("Mouse", "MouseExtension", "com.apple.Mouse-Settings.extension"))
        }
        if hardware.trackpad {
            panes.append(.init("Trackpad", "TrackpadExtension", "com.apple.Trackpad-Settings.extension",
                               synonyms: ["gestures"]))
        }
        return panes
    }
}
