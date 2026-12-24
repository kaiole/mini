import Foundation
import MiniCore

struct FolderScan: Sendable {
    private(set) var paths: [String] = []
    private(set) var denied: String?

    init(_ patterns: FolderSearch) {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey, .isHiddenKey, .nameKey]
        let exclusions = patterns.exclude.map { Paths.expanded($0).lowercased().split(separator: "/") }
        var found = Set<String>()
        var denied: String?

        func excluded(_ url: URL) -> Bool {
            guard !exclusions.isEmpty else { return false }
            let path = url.path.lowercased().split(separator: "/")
            return exclusions.contains { pattern in
                path.starts(with: pattern) { name, rule in rule == "*" || name == rule }
            }
        }

        func read<T>(_ url: URL, _ body: () throws -> T) -> T? {
            do {
                return try body()
            } catch CocoaError.fileReadNoPermission {
                denied = denied ?? url.path
            } catch {}
            return nil
        }

        func children(_ parent: URL, matching part: Substring) -> [URL] {
            if part != "*" { return [parent.appending(component: String(part), directoryHint: .isDirectory)] }
            return read(parent) {
                try fm.contentsOfDirectory(at: parent, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)
            } ?? []
        }

        let root = URL(filePath: "/", directoryHint: .isDirectory)
        for pattern in patterns.include {
            var matches = excluded(root) ? [] : [root]
            var expanding = false
            for part in Paths.expanded(pattern).split(separator: "/") {
                if matches.isEmpty { break }
                if part == "*" { expanding = true }
                var next: [URL] = []
                for parent in matches {
                    if Task.isCancelled { return }
                    for url in children(parent, matching: part) {
                        if Task.isCancelled { return }
                        guard !excluded(url), let values = read(url, { try url.resourceValues(forKeys: keys) }),
                              values.isDirectory == true, values.isSymbolicLink != true, values.isPackage != true,
                              !expanding || values.isHidden != true else { continue }
                        let name = values.name ?? url.lastPathComponent
                        next.append(parent.appending(component: name, directoryHint: .isDirectory))
                    }
                }
                matches = next
            }
            found.formUnion(matches.map(\.path))
        }
        paths = found.sorted()
        self.denied = denied
    }
}

@MainActor
final class FolderIndex {
    private(set) var catalog = Catalog()
    var onChange: () -> Void = {}
    var onDenied: (String) -> Void = { _ in }
    private var patterns = FolderSearch()
    private var paths: [String] = []
    private(set) var scan: Task<Void, Never>?

    func configure(_ patterns: FolderSearch, visible: Bool) {
        guard patterns != self.patterns else { return }
        scan?.cancel()
        scan = nil
        self.patterns = patterns
        if !visible || patterns.include.isEmpty {
            paths = []
            catalog = Catalog()
        } else {
            refresh()
        }
    }

    func refresh() {
        guard !patterns.include.isEmpty else { return }
        scan?.cancel()
        scan = Task.detached(priority: .userInitiated) { [weak self, patterns, paths] in
            let result = FolderScan(patterns)
            guard !Task.isCancelled else { return }
            let catalog = result.paths == paths ? nil : Catalog(folderPaths: result.paths)
            await self?.finish(result, catalog: catalog)
        }
    }

    private func finish(_ result: FolderScan, catalog: Catalog?) {
        guard !Task.isCancelled else { return }
        if let catalog {
            self.catalog = catalog
            paths = result.paths
            onChange()
        }
        if let path = result.denied { onDenied(path) }
    }
}
