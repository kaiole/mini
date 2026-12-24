import AppKit
import MiniCore

/// The launcher's window: it takes keys without activating mini, so the app the user was in
/// stays active, including over a full-screen app.
final class LauncherPanel: NSPanel {
    /// Sees each key-down and key-up first; true keeps it from the field.
    var key: (NSEvent) -> Bool = { _ in false }

    init() {
        // nonactivatingPanel takes effect only when set at creation.
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown || event.type == .keyUp, key(event) { return }
        super.sendEvent(event)
    }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

struct ResultRow {
    let entry: Entry
    let detail: String?
    let abbreviatedDetail: String?

    static func rows(for entries: [Entry], showCategory: Bool) -> [ResultRow] {
        var titles: [String: Int] = [:]
        var folderKeys: [String: [Substring]] = [:]
        for entry in entries {
            titles[entry.title, default: 0] += 1
            if case .openFolder(let path) = entry.action, let key = entry.shortcutLabel {
                folderKeys[path, default: []].append(key[...])
            }
        }
        let shortKeys = abbreviate(folderKeys.values.filter { $0.count > 1 })
        var locations: [String: [String: Int]] = [:]
        for entry in entries where titles[entry.title, default: 0] > 1 {
            if let location = entry.location {
                locations[entry.title, default: [:]][location, default: 0] += 1
            }
        }
        let shortLocations = locations.filter { $0.value.count > 1 }.mapValues { counts in
            abbreviate([counts.keys.map { $0[...] }])
        }
        return entries.map { entry in
            let duplicate = titles[entry.title, default: 0] > 1
            if duplicate, let location = entry.location {
                let shared = (locations[entry.title]?[location] ?? 0) > 1
                let detail = shared ? "\(entry.category) · \(location)" : location
                let short = shortLocations[entry.title]?[location].map {
                    shared ? "\(entry.category.prefix(1)) · \($0)" : $0
                }
                return ResultRow(entry: entry, detail: detail, abbreviatedDetail: short)
            }
            if case .openDiscoveredFolder = entry.action {
                return ResultRow(entry: entry, detail: entry.location, abbreviatedDetail: nil)
            }
            if case .openFolder = entry.action, let key = entry.shortcutLabel {
                return ResultRow(entry: entry, detail: key, abbreviatedDetail: shortKeys[key])
            }
            let detail = entry.shortcutLabel ?? (duplicate || showCategory ? entry.category : nil)
            return ResultRow(entry: entry, detail: detail, abbreviatedDetail: nil)
        }
    }

    // Keep each branching character: a third key can shorten the prefix shared by the whole group.
    private static func abbreviate(_ groups: [[Substring]]) -> [String: String] {
        // Full and abbreviated labels can appear side by side.
        var omission = "…"
        for key in groups.joined() {
            while key.contains(omission) { omission += "…" }
        }
        var pending = groups
        var labels: [String: String] = [:]
        while let group = pending.popLast() {
            let shared = group.dropFirst().reduce(String(group[0])) { $0.commonPrefix(with: $1) }.count
            var branches: [Character: [Substring]] = [:]
            for key in group {
                let rest = key.dropFirst(shared)
                if shared > 0 { labels[key.base, default: ""] += omission }
                guard let first = rest.first else { continue }
                labels[key.base, default: ""].append(first)
                branches[first, default: []].append(rest.dropFirst())
            }
            for branch in branches.values {
                if branch.count == 1 {
                    let tail = branch[0]
                    labels[tail.base, default: ""] += tail
                } else {
                    pending.append(branch)
                }
            }
        }
        return labels.filter { $0.value != omission }
    }
}

struct RowStyle {
    var titleFont = NSFont.systemFont(ofSize: 16)
    var detailFont = NSFont.systemFont(ofSize: 13)
    var text = NSColor.white
    var secondary = NSColor.gray
    var selectedText = NSColor.white
    var selectionFill = NSColor.clear
    var selectionRadius: CGFloat = 8
    var rowHeight: CGFloat = 34
    var iconSize: CGFloat = 24
    var showIcons = true
    var selectedSecondary = NSColor.gray
    var selectionBorderWidth: CGFloat = 0
    var selectionBorderColor = NSColor(srgbRed: 0.2, green: 0.2, blue: 0.2, alpha: 1)
    var padding: CGFloat = 10
    var iconSpacing: CGFloat = 10

    func inset(for width: CGFloat) -> CGFloat {
        min(padding, width / 6)
    }

    func borderWidth(for width: CGFloat) -> CGFloat {
        min(selectionBorderWidth, inset(for: width))
    }

    func iconSize(for width: CGFloat) -> CGFloat {
        showIcons ? min(iconSize, width / 3) : 0
    }

    func minimumHeight(for width: CGFloat, textHeight: CGFloat) -> CGFloat {
        max(textHeight, iconSize(for: width)) + 4 + 2 * borderWidth(for: width)
    }
}

final class SelectionRowView: NSTableRowView {
    var style = RowStyle()

    override var isEmphasized: Bool {
        get { true }
        set {}
    }

    override var isSelected: Bool {
        didSet {
            for case let cell as ResultCell in subviews { cell.isSelected = isSelected }
        }
    }

    override func drawSelection(in dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0, dy: max(0, (bounds.height - style.rowHeight) / 2))
        guard !rect.isEmpty else { return }
        let radius = min(style.selectionRadius, min(rect.width, rect.height) / 2)
        let outline = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        style.selectionFill.setFill()
        outline.fill()

        let width = style.borderWidth(for: rect.width)
        guard width > 0 else { return }
        let interior = rect.insetBy(dx: width, dy: width)
        if !interior.isEmpty {
            let innerRadius = max(0, radius - width)
            outline.appendRoundedRect(interior, xRadius: innerRadius, yRadius: innerRadius)
            outline.windingRule = .evenOdd
        }
        style.selectionBorderColor.setFill()
        outline.fill()
    }
}

final class ResultCell: NSView {
    static let identifier = NSUserInterfaceItemIdentifier("result")

    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")
    private var style = RowStyle()
    private var tintsIcon = false
    private var detailVariants: (full: String, abbreviated: String, width: CGFloat)?

    var isSelected = false {
        didSet { applyColors() }
    }

    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        for label in [titleLabel, detailLabel] {
            label.maximumNumberOfLines = 1
            addSubview(label)
        }
        detailLabel.lineBreakMode = .byTruncatingTail
        iconView.imageScaling = .scaleProportionallyUpOrDown
        addSubview(iconView)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func configure(row: ResultRow, icon: NSImage?, style: RowStyle, selected: Bool) {
        self.style = style
        tintsIcon = if case .symbol = row.entry.icon { true } else { false }
        switch row.entry.action {
        case .openFolder, .openDiscoveredFolder: titleLabel.lineBreakMode = .byTruncatingMiddle
        default: titleLabel.lineBreakMode = .byTruncatingTail
        }
        titleLabel.stringValue = row.entry.title
        titleLabel.font = style.titleFont
        detailLabel.stringValue = row.detail ?? ""
        detailLabel.font = style.detailFont
        detailLabel.isHidden = row.detail == nil
        if let abbreviated = row.abbreviatedDetail, let size = detailLabel.cell?.cellSize {
            detailVariants = (detailLabel.stringValue, abbreviated, ceil(size.width))
        } else {
            detailVariants = nil
        }
        iconView.image = icon
        iconView.isHidden = !style.showIcons
        isSelected = selected
        needsLayout = true
    }

    private func applyColors() {
        let text = isSelected ? style.selectedText : style.text
        titleLabel.textColor = text
        detailLabel.textColor = isSelected ? style.selectedSecondary : style.secondary
        iconView.contentTintColor = tintsIcon ? text : nil
    }

    override func layout() {
        super.layout()
        let height = bounds.height
        let inset = style.inset(for: bounds.width)
        var x = inset
        if style.showIcons {
            let size = style.iconSize(for: bounds.width)
            iconView.frame = NSRect(x: x, y: (height - size) / 2, width: size, height: size)
            x += size + min(style.iconSpacing, (bounds.width - 2 * inset - size) / 4)
        }
        let available = max(0, bounds.width - x - inset)
        let gap: CGFloat = detailLabel.isHidden ? 0 : min(12, available / 6)
        var detailWidth: CGFloat = 0
        if !detailLabel.isHidden, let cell = detailLabel.cell {
            let titleWidth = ceil(titleLabel.cell?.cellSize.width ?? available)
            let limit = max(available * 0.45, available - titleWidth - gap)
            if let detail = detailVariants {
                let text = detail.width > limit ? detail.abbreviated : detail.full
                if detailLabel.stringValue != text { detailLabel.stringValue = text }
            }
            let size = cell.cellSize
            detailWidth = min(ceil(size.width), limit)
            detailLabel.frame = NSRect(x: bounds.width - inset - detailWidth, y: (height - size.height) / 2,
                                       width: detailWidth, height: size.height)
        }
        let titleHeight = titleLabel.intrinsicContentSize.height
        titleLabel.frame = NSRect(x: x, y: (height - titleHeight) / 2, width: max(0, available - detailWidth - gap),
                                  height: titleHeight)
    }
}

extension NSColor {
    convenience init(_ rgb: RGB, alpha: Double = 1) {
        self.init(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: rgb.alpha * alpha)
    }
}

extension NSFont {
    static func named(_ name: String, size: CGFloat, weight: Theme.FontWeight? = nil) -> NSFont {
        let requestedWeight: NSFont.Weight? = switch weight {
        case .light: .light
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case nil: nil
        }
        guard name != "system", let face = NSFont(name: name, size: size) else {
            return .systemFont(ofSize: size, weight: requestedWeight ?? .regular)
        }
        guard let requestedWeight, let family = face.familyName else { return face }

        let style = face.fontDescriptor.symbolicTraits.intersection([.italic, .condensed, .expanded])
        let traits: [NSFontDescriptor.TraitKey: Any] = [.weight: requestedWeight.rawValue, .symbolic: style.rawValue]
        let descriptor = NSFontDescriptor(fontAttributes: [.family: family, .traits: traits])
        return NSFont(descriptor: descriptor, size: size) ?? face
    }

    var lineHeight: CGFloat { ceil(NSLayoutManager().defaultLineHeight(for: self)) }
}
