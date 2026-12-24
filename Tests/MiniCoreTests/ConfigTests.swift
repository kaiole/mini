import Testing
@testable import MiniCore

@Suite struct ConfigTests {
    @Test func emptyFileGivesDefaults() throws {
        #expect(try Config.parse("") == Config())
        #expect(try Theme.parse("") == Theme())
    }

    @Test func readsEverySetting() throws {
        let config = try Config.parse("""
            [general]
            hotkey = "ctrl+opt+k"
            launch_at_login = true
            max_results = 9

            [search]
            fuzzy = false
            learn_preferences = false

            [applications]
            include_background = true
            include_agents = false
            exclude = ["Books", "  cHess ", "CHESS"]

            [folder_search]
            include = [
                "~/school/*/*",
                "/Users/Shared/*/projects/*",
                "~/personal",
            ]
            exclude = ["~/school/2025", "/Users/Shared/*/projects/old"]

            [features]
            applications = false
            system_settings = false
            power_commands = false
            caffeine = false
            trash = false

            [aliases]
            term = "Ghostty"

            [folders]
            vault = "~/vault"
            """)
        #expect(config.hotkey == Hotkey(key: "k", modifiers: [.ctrl, .opt]))
        #expect(config.launchAtLogin && config.maxResults == 9 && !config.fuzzy && !config.learnPreferences)
        #expect(config.applications.includeBackground && !config.applications.includeAgents)
        #expect(config.applications.exclude == ["books", "chess"])
        #expect(config.folderSearch.include == ["~/school/*/*", "/Users/Shared/*/projects/*", "~/personal"])
        #expect(config.folderSearch.exclude == ["~/school/2025", "/Users/Shared/*/projects/old"])
        let f = config.features
        #expect(!f.applications && !f.systemSettings && !f.powerCommands && !f.caffeine && !f.trash)
        #expect(config.aliases.map(\.target) == ["Ghostty"])
        #expect(config.folders.map(\.target) == ["~/vault"])
    }

    private func error(_ text: String) -> ConfigError? {
        do {
            _ = try Config.parse(text)
            return nil
        } catch {
            return error
        }
    }

    @Test func rejectsUnknownKeysWithTheirLine() {
        let e = error("[general]\nmax_results = 3\nhotkee = \"cmd+k\"")
        #expect(e?.line == 3)
        #expect(e?.describe(file: "config.toml").hasPrefix("config.toml, line 3") == true)
    }

    @Test(arguments: [
        "[general]\nmax_results = \"6\"",
        "[general]\nmax_results = 0",
        "[applications]\ninclude_agents = 1",
        "[applications]\ninclude_background = \"true\"",
        "[applications]\nexclude = \"Books\"",
        "[applications]\nexclude = [\"Chess\", false]",
        "[applications]\nexclude = [\"  \"]",
        "[general]\nhotkey = \"space\"",
        "[general]\nhotkey = \"cmd+hyper+k\"",
        "[folders]\nvault = \"vault\"",
        "[folders]\nvault = \"$HOME/vault\"",
        "[aliases]\nterm = \"\"",
        "[general\nhotkey = \"cmd+k\"",
        "[aliases]\nVault = \"Obsidian\"\n[folders]\n\" vault \" = \"~/vault\"",
    ])
    func rejectsWrongTypesAndValues(_ text: String) {
        #expect(error(text) != nil)
    }

    @Test(arguments: [
        #""~/work""#, #"[4]"#, #"["~/ok", "relative"]"#, #"["$HOME"]"#,
        #"["~/projects/**"]"#, #"["/projects/foo*"]"#, #"["~/projects/../*"]"#,
        #"["~/./work"]"#, #"["~/work\u0000/ignored"]"#,
    ])
    func rejectsInvalidFolderPatterns(_ value: String) {
        for key in ["include", "exclude"] {
            let problem = error("[folder_search]\n\(key) = \(value)")
            #expect(problem?.key == "folder_search.\(key)")
            #expect(problem?.line == 2)
        }
    }

    @Test func userTablesAcceptAnyKey() throws {
        let config = try Config.parse("[aliases]\n\"my app\" = \"Ghostty\"\nconfig = \"Ghostty\"")
        #expect(config.aliases.map(\.normalizedKey) == ["my app", "config"])
    }

    @Test func themeValidation() throws {
        let theme = try Theme.parse("[window]\nwidth = 700\nblur = true\n[selection]\nbackground = \"#FF0000\"")
        #expect(theme.window.width == 700 && theme.window.blur)
        #expect(theme.selection.background == RGB(hex: "#ff0000"))
        #expect(throws: ConfigError.self) { try Theme.parse("[window]\nopacity = 1.5") }
        #expect(throws: ConfigError.self) { try Theme.parse("[window]\nborder_color = \"red\"") }
        #expect(throws: ConfigError.self) { try Theme.parse("[window]\nwidht = 700") }
    }
}

@Suite struct HotkeyTests {
    @Test func parsesModifiersInAnyOrderAndCase() {
        #expect(Hotkey.parse("Shift+CMD+Space") == Hotkey(key: "space", modifiers: [.cmd, .shift]))
        #expect(Hotkey.parse("opt+f12")?.description == "opt+f12")
    }

    @Test func needsOneKeyAndAModifier() {
        #expect(Hotkey.parse("k") == nil)
        #expect(Hotkey.parse("cmd+k+j") == nil)
        #expect(Hotkey.parse("cmd+cmd+k") == nil)
        #expect(Hotkey.parse("cmd+") == nil)
    }

    @Test func carbonAndSymbolicModifiers() {
        #expect(Hotkey.standard.carbonModifiers == 0x100)
        #expect(Hotkey.standard.symbolicModifiers == 1 << 20)
        #expect(Hotkey.standard.ansiKeyCode == 49)
    }
}
