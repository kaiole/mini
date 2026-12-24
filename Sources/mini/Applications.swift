import AppKit

struct AppRecord: Equatable, Sendable {
    let path: String
    let name: String
    var backgroundOnly = false
    var agent = false
}

/// The applications search offers, rescanned when their folders change.
@MainActor
final class Applications {
    private(set) var records: [AppRecord] = []
    var onChange: () -> Void = {}
    private var stream: FSEventStreamRef?
    private var scanning = false
    private var rescanRequested = false

    nonisolated static let roots = ["/System/Applications", "/Applications", Paths.home + "/Applications",
                        "/System/Library/CoreServices/Applications"]
    /// Applications in folders that are not searched. See docs/spec/search.md, "Finder is named".
    nonisolated static let named = ["/System/Library/CoreServices/Finder.app"]

    func start() {
        records = Self.enumerate(excluding: Self.ownBundle)
        watch()
    }

    private static var ownBundle: (path: String, id: String?) {
        (Bundle.main.bundleURL.resolvingSymlinksInPath().path, Bundle.main.bundleIdentifier)
    }

    private func rescan() {
        guard !scanning else {
            rescanRequested = true
            return
        }
        scanning = true
        let own = Self.ownBundle
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let found = Self.enumerate(excluding: own)
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.finish(found) }
            }
        }
    }

    private func finish(_ found: [AppRecord]) {
        scanning = false
        if found != records {
            records = found
            onChange()
        }
        if rescanRequested {
            rescanRequested = false
            rescan()
        }
    }

    nonisolated static func enumerate(excluding own: (path: String, id: String?),
                                      roots: [String] = roots, named: [String] = named) -> [AppRecord] {
        let fm = FileManager.default
        var seen = Set<String>()
        var result: [AppRecord] = []

        func add(_ url: URL) {
            let resolved = url.resolvingSymlinksInPath()
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: resolved.path, isDirectory: &isDirectory), isDirectory.boolValue,
                  resolved.path != own.path, seen.insert(resolved.path).inserted else { return }
            let info = CFBundleCopyInfoDictionaryForURL(resolved as CFURL) as? [String: Any]
            if let id = own.id, info?["CFBundleIdentifier"] as? String == id { return }
            func flag(_ key: String) -> Bool {
                (info?[key] as? NSNumber)?.boolValue ?? (info?[key] as? NSString)?.boolValue ?? false
            }
            let name = (try? url.resourceValues(forKeys: [.localizedNameKey]).localizedName)
                ?? url.deletingPathExtension().lastPathComponent
            result.append(AppRecord(path: url.path, name: name.hasSuffix(".app") ? String(name.dropLast(4)) : name,
                                    backgroundOnly: flag("LSBackgroundOnly"), agent: flag("LSUIElement")))
        }

        func walk(_ directory: URL) {
            let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey]
            // macOS marks the /Applications/Safari.app symlink hidden, not the app it points to.
            guard let items = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys)) else { return }
            for item in items {
                if item.pathExtension.lowercased() == "app" {
                    add(item)
                    continue
                }
                let values = try? item.resourceValues(forKeys: keys)
                if values?.isDirectory == true, values?.isSymbolicLink != true, values?.isPackage != true {
                    walk(item)
                }
            }
        }

        for root in roots { walk(URL(fileURLWithPath: root)) }
        for path in named { add(URL(fileURLWithPath: path)) }
        return result
    }

    private func watch() {
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                           retain: nil, release: nil, copyDescription: nil)
        // The stream lives as long as the app and is never stopped. A root that does not exist yet,
        // as ~/Applications often does not, is watched from when it appears: seen on macOS 26.6.2.
        // WatchRoot adds an event when a root itself is created, moved or deleted.
        guard let stream = FSEventStreamCreate(kCFAllocatorDefault, { _, info, _, _, _, _ in
            guard let info else { return }
            let applications = Unmanaged<Applications>.fromOpaque(info).takeUnretainedValue()
            MainActor.assumeIsolated { applications.rescan() }
        }, &context, Self.roots as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 1.0,
           FSEventStreamCreateFlags(kFSEventStreamCreateFlagWatchRoot)) else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
        self.stream = stream
    }
}
