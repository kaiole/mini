import Foundation
import MiniCore

/// Learned preferences, kept in memory and written to Application Support after each change.
@MainActor
final class LearnedStore {
    private(set) var learned = Learned()
    private let url = URL(fileURLWithPath: Paths.learned)
    private let writes = DispatchQueue(label: "mini.learned")
    private var watcher: PathWatcher?

    func load() {
        if let data = FileManager.default.contents(atPath: url.path),
           let decoded = try? JSONDecoder().decode(Learned.self, from: data) {
            learned = decoded
        }
        let url = url
        watcher = PathWatcher(paths: {
            [url.path, url.deletingLastPathComponent().path].filter { FileManager.default.fileExists(atPath: $0) }
        }) { [weak self] in
            // Deleting the file resets learning.
            if !FileManager.default.fileExists(atPath: url.path) { self?.learned = Learned() }
        }
        watcher?.start()
    }

    func record(query: String, id: String) {
        learned.record(query: query, id: id)
        guard let data = try? JSONEncoder().encode(learned) else { return }
        let url = url
        writes.async { [weak self] in
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.watcher?.start() } }
        }
    }

    /// Waits for writes already started.
    func flush() { writes.sync {} }
}
