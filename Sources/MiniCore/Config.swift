import Foundation

/// Why a configuration file was rejected.
public struct ConfigError: Error, Equatable, Sendable {
    public let line: Int?
    public let key: String?
    public let message: String

    public init(line: Int?, key: String?, message: String) {
        self.line = line
        self.key = key
        self.message = message
    }

    init(_ error: TOMLError) {
        self.init(line: error.line, key: nil, message: error.message)
    }

    /// One line for the panel, such as "config.toml, line 3: general.max_results must be a positive integer".
    public func describe(file: String) -> String {
        let place = line.map { "\(file), line \($0)" } ?? file
        return "\(place): " + (key.map { "\($0) " } ?? "") + message
    }
}

public struct Features: Equatable, Sendable {
    public var applications = true
    public var systemSettings = true
    public var powerCommands = true
    public var caffeine = true
    public var trash = true
    public init() {}
}

public struct ApplicationFilter: Equatable, Sendable {
    public var includeBackground = false
    public var includeAgents = true
    public var exclude: Set<String> = []
}

public struct FolderSearch: Equatable, Sendable {
    public var include: [String] = []
    public var exclude: [String] = []
    public init() {}
}

/// An alias or a folder: a search term and what it leads to.
public struct Shortcut: Equatable, Sendable {
    /// The key as written, without surrounding whitespace.
    public let key: String
    /// The key as queries are compared with it.
    public let normalizedKey: String
    public let target: String
}

/// The behavior settings of config.toml.
public struct Config: Equatable, Sendable {
    public var hotkey = Hotkey.standard
    public var launchAtLogin = false
    public var maxResults = 6
    public var fuzzy = true
    public var learnPreferences = true
    public var features = Features()
    public var applications = ApplicationFilter()
    public var folderSearch = FolderSearch()
    public var aliases: [Shortcut] = []
    public var folders: [Shortcut] = []

    public init() {}

    public static func parse(_ text: String) throws(ConfigError) -> Config {
        let root: TOMLTable
        do { root = try TOML.parse(text) } catch { throw ConfigError(error) }
        let sections = try Section.top(root, known: ["general", "search", "features", "applications",
                                                    "folder_search", "aliases", "folders"])
        var config = Config()

        if let general = sections["general"] {
            try general.only(["hotkey", "launch_at_login", "max_results"])
            if let text = try general.string("hotkey") {
                guard let hotkey = Hotkey.parse(text) else {
                    throw general.fail("hotkey", "must be one key with one or more of cmd, opt, ctrl and shift, such as \"cmd+space\"")
                }
                config.hotkey = hotkey
            }
            config.launchAtLogin = try general.bool("launch_at_login") ?? config.launchAtLogin
            if let max = try general.integer("max_results") {
                guard max > 0 else { throw general.fail("max_results", "must be a positive integer") }
                config.maxResults = max
            }
        }
        if let search = sections["search"] {
            try search.only(["fuzzy", "learn_preferences"])
            config.fuzzy = try search.bool("fuzzy") ?? config.fuzzy
            config.learnPreferences = try search.bool("learn_preferences") ?? config.learnPreferences
        }
        if let apps = sections["applications"] {
            try apps.only(["include_background", "include_agents", "exclude"])
            config.applications.includeBackground = try apps.bool("include_background") ?? false
            config.applications.includeAgents = try apps.bool("include_agents") ?? true
            let names = try apps.strings("exclude").map(Search.normalize)
            guard !names.contains("") else { throw apps.fail("exclude", "must contain nonempty application names") }
            config.applications.exclude = Set(names)
        }
        if let folders = sections["folder_search"] {
            try folders.only(["include", "exclude"])
            config.folderSearch.include = try folders.folderPatterns("include")
            config.folderSearch.exclude = try folders.folderPatterns("exclude")
        }
        if let features = sections["features"] {
            try features.only(["applications", "system_settings", "power_commands", "caffeine", "trash"])
            config.features.applications = try features.bool("applications") ?? true
            config.features.systemSettings = try features.bool("system_settings") ?? true
            config.features.powerCommands = try features.bool("power_commands") ?? true
            config.features.caffeine = try features.bool("caffeine") ?? true
            config.features.trash = try features.bool("trash") ?? true
        }

        var seen: [String: String] = [:]
        func shortcuts(_ name: String, check: (Section, String, String) throws(ConfigError) -> Void) throws(ConfigError) -> [Shortcut] {
            guard let section = sections[name] else { return [] }
            var result: [Shortcut] = []
            for key in section.table.keys {
                let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
                let normalized = trimmed.lowercased()
                guard !normalized.isEmpty else { throw section.fail(key, "is an empty key") }
                if let other = seen[normalized] {
                    throw section.fail(key, "repeats the key \(other)")
                }
                seen[normalized] = "\(name).\(key)"
                guard let target = try section.string(key) else { continue }
                try check(section, key, target)
                result.append(Shortcut(key: trimmed, normalizedKey: normalized, target: target))
            }
            return result
        }
        config.aliases = try shortcuts("aliases") { section, key, target throws(ConfigError) in
            if target.trimmingCharacters(in: .whitespaces).isEmpty {
                throw section.fail(key, "must name an application")
            }
        }
        config.folders = try shortcuts("folders") { section, key, target throws(ConfigError) in
            if !(target.hasPrefix("/") || target.hasPrefix("~/")) {
                throw section.fail(key, "must be an absolute path or start with ~/")
            }
        }
        return config
    }
}

/// One [table] of a configuration file, read with the file's rules for keys and types.
struct Section {
    let name: String
    let table: TOMLTable

    static func top(_ root: TOMLTable, known: [String]) throws(ConfigError) -> [String: Section] {
        var result: [String: Section] = [:]
        for key in root.keys {
            let line = root.line(of: key)
            guard known.contains(key) else {
                throw ConfigError(line: line, key: key, message: "is not a setting mini knows")
            }
            guard case .table(let table) = root[key] else {
                throw ConfigError(line: line, key: key, message: "must be a table, written [\(key)]")
            }
            result[key] = Section(name: key, table: table)
        }
        return result
    }

    func fail(_ key: String, _ message: String) -> ConfigError {
        ConfigError(line: table.line(of: key) ?? table.line, key: "\(name).\(key)", message: message)
    }

    func only(_ known: [String]) throws(ConfigError) {
        for key in table.keys where !known.contains(key) {
            throw fail(key, "is not a setting mini knows")
        }
    }

    func bool(_ key: String) throws(ConfigError) -> Bool? {
        guard let value = table[key] else { return nil }
        guard case .boolean(let b) = value else { throw fail(key, "must be true or false") }
        return b
    }

    func string(_ key: String) throws(ConfigError) -> String? {
        guard let value = table[key] else { return nil }
        guard case .string(let s) = value else { throw fail(key, "must be a quoted string") }
        return s
    }

    func strings(_ key: String) throws(ConfigError) -> [String] {
        guard let value = table[key] else { return [] }
        guard case .array(let values) = value else { throw fail(key, "must be an array of strings") }
        var strings: [String] = []
        for value in values {
            guard case .string(let s) = value else { throw fail(key, "must contain only strings") }
            strings.append(s)
        }
        return strings
    }

    func folderPatterns(_ key: String) throws(ConfigError) -> [String] {
        let patterns = try strings(key)
        for path in patterns {
            guard (path.hasPrefix("/") || path.hasPrefix("~/")), !path.utf8.contains(0) else {
                throw fail(key, "paths must be absolute or start with ~/")
            }
            for part in path.split(separator: "/") {
                if part == "." || part == ".." { throw fail(key, "paths cannot contain . or .. components") }
                if part != "*" && part.contains("*") { throw fail(key, "use * only as a whole folder name") }
            }
        }
        return patterns
    }

    func integer(_ key: String) throws(ConfigError) -> Int? {
        guard let value = table[key] else { return nil }
        guard case .integer(let n) = value else { throw fail(key, "must be a whole number") }
        return Int(n)
    }

    func number(_ key: String) throws(ConfigError) -> Double? {
        switch table[key] {
        case nil: return nil
        case .integer(let n): return Double(n)
        case .float(let d) where d.isFinite: return d
        default: throw fail(key, "must be a number")
        }
    }
}
