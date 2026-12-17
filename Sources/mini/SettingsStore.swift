import Foundation
import MiniCore

enum Paths {
    static let home = NSHomeDirectory()
    static let configDirectory = home + "/.config/mini"
    static let config = configDirectory + "/config.toml"
    static let theme = configDirectory + "/theme.toml"
    static let learned = home + "/Library/Application Support/mini/learned.json"

    static func abbreviated(_ path: String) -> String { (path as NSString).abbreviatingWithTildeInPath }
    static func expanded(_ path: String) -> String { (path as NSString).expandingTildeInPath }
}

/// The configuration last accepted from each file, and why the file's current contents were not.
@MainActor
final class SettingsStore {
    private(set) var config = Config()
    private(set) var theme = Theme()
    private(set) var configDiagnostic: String?
    private(set) var themeDiagnostic: String?
    /// False while config is the defaults only because config.toml was rejected at launch.
    private(set) var configAccepted = false
    var onChange: () -> Void = {}
    private var watcher: PathWatcher?

    enum FileRead: Sendable {
        case missing
        case text(String)
        case unreadable(String)
    }

    func loadNow() {
        apply(config: Self.read(Paths.config), theme: Self.read(Paths.theme))
    }

    func startWatching() {
        watcher = PathWatcher(paths: Self.watchedPaths) { [weak self] in self?.reload() }
        watcher?.start()
    }

    private func reload() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let config = Self.read(Paths.config), theme = Self.read(Paths.theme)
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.apply(config: config, theme: theme) }
            }
        }
    }

    private func apply(config configFile: FileRead, theme themeFile: FileRead) {
        let before = (config, theme, configDiagnostic, themeDiagnostic)
        switch configFile {
        case .missing:
            config = Config()
            configDiagnostic = nil
            configAccepted = true
        case .unreadable(let why):
            configDiagnostic = "config.toml " + why
        case .text(let text):
            do {
                config = try Config.parse(text)
                configDiagnostic = nil
                configAccepted = true
            } catch {
                configDiagnostic = error.describe(file: "config.toml")
            }
        }
        switch themeFile {
        case .missing:
            theme = Theme()
            themeDiagnostic = nil
        case .unreadable(let why):
            themeDiagnostic = "theme.toml " + why
        case .text(let text):
            do {
                theme = try Theme.parse(text)
                themeDiagnostic = nil
            } catch {
                themeDiagnostic = error.describe(file: "theme.toml")
            }
        }
        if before != (config, theme, configDiagnostic, themeDiagnostic) { onChange() }
    }

    nonisolated static func read(_ path: String) -> FileRead {
        guard FileManager.default.fileExists(atPath: path) else { return .missing }
        guard let data = FileManager.default.contents(atPath: path) else { return .unreadable("cannot be read") }
        guard let text = String(data: data, encoding: .utf8) else { return .unreadable("is not UTF-8") }
        return .text(text)
    }

    /// The configuration directory or its nearest existing ancestor, each file, and the directory
    /// each file's symlink leads to, where a dotfiles repository replaces it.
    nonisolated static func watchedPaths() -> [String] {
        let candidates = [Paths.configDirectory, Paths.home + "/.config", Paths.home]
        var paths = Array(candidates.first { FileManager.default.fileExists(atPath: $0) }.map { [$0] } ?? [])
        for file in [Paths.config, Paths.theme] {
            paths.append(file)
            paths.append(URL(fileURLWithPath: file).resolvingSymlinksInPath().deletingLastPathComponent().path)
        }
        return paths
    }
}
