import Foundation

/// Calls back after something changes at any of the paths: entries added, removed or renamed in a
/// directory, or a file written, replaced or deleted. A path that does not exist is skipped, so
/// paths() names an existing ancestor of whatever may appear. It is asked again after each change.
@MainActor
final class PathWatcher {
    private let paths: () -> [String]
    private let onChange: () -> Void
    private var sources: [any DispatchSourceFileSystemObject] = []
    private var scheduled = false

    init(paths: @escaping () -> [String], onChange: @escaping () -> Void) {
        self.paths = paths
        self.onChange = onChange
    }

    func start() {
        for source in sources { source.cancel() }
        sources = []
        for path in Set(paths()) {
            let fd = open(path, O_EVTONLY)
            guard fd >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd, eventMask: [.write, .delete, .rename, .extend, .attrib, .link, .revoke], queue: .main)
            source.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.changed() } }
            source.setCancelHandler { close(fd) }
            source.resume()
            sources.append(source)
        }
    }

    private func changed() {
        guard !scheduled else { return }
        scheduled = true
        // An editor's save can be several events: a write, a rename, a delete.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.scheduled = false
                self.start()
                self.onChange()
            }
        }
    }
}
