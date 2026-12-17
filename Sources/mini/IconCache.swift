import AppKit

/// File icons, rendered off the main thread so that a row never waits for its icon.
@MainActor
final class IconCache {
    private var images: [String: NSImage] = [:]
    private var requested: Set<String> = []
    private var pointSize: CGFloat = 24
    var onLoad: (String) -> Void = { _ in }

    func setSize(_ size: CGFloat) {
        guard size != pointSize else { return }
        pointSize = size
        images = [:]
        requested = []
    }

    /// The icon if it is loaded; otherwise nil, and onLoad is called once it is.
    func icon(forFile path: String) -> NSImage? {
        if let image = images[path] { return image }
        load([path])
        return nil
    }

    func load(_ paths: [String]) {
        let wanted = paths.filter { requested.insert($0).inserted }
        guard !wanted.isEmpty else { return }
        let size = pointSize
        let scale = NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            for path in wanted {
                let icon = NSWorkspace.shared.icon(forFile: path)
                var rect = NSRect(x: 0, y: 0, width: size * scale, height: size * scale)
                guard let image = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { continue }
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        guard let self, self.pointSize == size else { return }
                        self.images[path] = NSImage(cgImage: image, size: NSSize(width: size, height: size))
                        self.onLoad(path)
                    }
                }
            }
        }
    }
}
