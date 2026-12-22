import AppKit
import UniformTypeIdentifiers

@MainActor
final class IconCache {
    private var images: [Icon: NSImage] = [:]
    private var requested: Set<Icon> = []
    private var pointSize: CGFloat = 24
    var onLoad: (Icon) -> Void = { _ in }

    func setSize(_ size: CGFloat) {
        guard size != pointSize else { return }
        pointSize = size
        images = [:]
        requested = []
    }

    func image(for icon: Icon) -> NSImage? {
        if let image = images[icon] { return image }
        load([icon])
        return nil
    }

    func load(_ icons: [Icon]) {
        let wanted = icons.filter { requested.insert($0).inserted }
        guard !wanted.isEmpty else { return }
        let size = pointSize
        let scale = NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let renderer = IconRenderer(pixels: size * scale)
            for icon in wanted {
                guard let image = renderer.render(icon) else { continue }
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        guard let self, self.pointSize == size else { return }
                        self.images[icon] = NSImage(cgImage: image, size: NSSize(width: size, height: size))
                        self.onLoad(icon)
                    }
                }
            }
        }
    }
}

final class IconRenderer {
    private let pixels: CGFloat
    private let workspace = NSWorkspace.shared
    // NSWorkspace can return drawable placeholders for both missing type and file icons.
    private lazy var placeholders = [UTType.data, .item, .applicationExtension].compactMap {
        draw(workspace.icon(for: $0))?.dataProvider?.data
    }

    init(pixels: CGFloat) {
        self.pixels = pixels
    }

    func render(_ icon: Icon) -> CGImage? {
        switch icon {
        case .file(let path):
            return draw(workspace.icon(forFile: path))
        case .settings(let sources):
            for source in sources {
                let candidate: NSImage
                switch source {
                case .type(let identifier):
                    guard let type = UTType(identifier) else { continue }
                    candidate = workspace.icon(for: type)
                case .bundle(let path):
                    // A legacy CFBundleIconFile alone can yield the generic plug-in, notably for Battery.
                    guard let info = Bundle(path: path)?.infoDictionary,
                          info["CFBundleIcons"] != nil || info["CFBundleIconName"] != nil else { continue }
                    candidate = workspace.icon(forFile: path)
                }
                guard let image = draw(candidate), let data = image.dataProvider?.data,
                      !placeholders.contains(where: { CFEqual(data, $0) }) else { continue }
                return image
            }
            return draw(workspace.icon(forFile: SettingsPane.app))
        case .symbol:
            return nil
        }
    }

    private func draw(_ image: NSImage) -> CGImage? {
        var rect = NSRect(x: 0, y: 0, width: pixels, height: pixels)
        return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
}
