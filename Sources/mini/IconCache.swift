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
            for icon in wanted {
                guard let image = icon.render(pixels: size * scale) else { continue }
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

extension Icon {
    func render(pixels: CGFloat) -> CGImage? {
        func draw(_ image: NSImage) -> CGImage? {
            var rect = NSRect(x: 0, y: 0, width: pixels, height: pixels)
            return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
        }

        let workspace = NSWorkspace.shared
        switch self {
        case .file(let path):
            return draw(workspace.icon(forFile: path))
        case .settings(let path, let identifier):
            // NSWorkspace can return drawable placeholders for both missing type and file icons.
            func artwork(_ source: NSImage) -> CGImage? {
                guard let image = draw(source), let data = image.dataProvider?.data else { return nil }
                for type: UTType in [.data, .item, .applicationExtension] {
                    if let placeholder = draw(workspace.icon(for: type))?.dataProvider?.data,
                       CFEqual(data, placeholder) { return nil }
                }
                return image
            }

            if let identifier, let type = UTType(identifier), let image = artwork(workspace.icon(for: type)) {
                return image
            }
            // A legacy CFBundleIconFile alone can yield the generic plug-in, notably for Battery.
            if let info = Bundle(path: path)?.infoDictionary,
               info["CFBundleIcons"] != nil || info["CFBundleIconName"] != nil,
               let image = artwork(workspace.icon(forFile: path)) { return image }
            return draw(workspace.icon(forFile: SettingsPane.app))
        case .symbol:
            return nil
        }
    }
}
