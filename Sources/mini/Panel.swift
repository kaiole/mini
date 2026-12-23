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

    static func rows(for entries: [Entry], showCategory: Bool) -> [ResultRow] {
        var titles: [String: Int] = [:]
        for entry in entries { titles[entry.title, default: 0] += 1 }
        return entries.map { entry in
            let detail: String? = if titles[entry.title, default: 0] > 1 {
                entry.location ?? entry.shortcutLabel ?? entry.category
            } else {
                entry.shortcutLabel ?? (showCategory ? entry.category : nil)
            }
            return ResultRow(entry: entry, detail: detail)
        }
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
    var spacing: CGFloat = 4
    var iconSize: CGFloat = 24
    var showIcons = true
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
        style.selectionFill.setFill()
        let rect = bounds.insetBy(dx: 0, dy: style.spacing / 2)
        NSBezierPath(roundedRect: rect, xRadius: style.selectionRadius, yRadius: style.selectionRadius).fill()
    }
}

final class ResultCell: NSView {
    static let identifier = NSUserInterfaceItemIdentifier("result")
    private static let inset: CGFloat = 10

    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")
    private var style = RowStyle()
    private var tintsIcon = false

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
        titleLabel.lineBreakMode = if case .openFolder = row.entry.action { .byTruncatingMiddle } else { .byTruncatingTail }
        titleLabel.stringValue = row.entry.title
        titleLabel.font = style.titleFont
        detailLabel.stringValue = row.detail ?? ""
        detailLabel.font = style.detailFont
        detailLabel.isHidden = row.detail == nil
        iconView.image = icon
        iconView.isHidden = !style.showIcons
        isSelected = selected
        needsLayout = true
    }

    private func applyColors() {
        let text = isSelected ? style.selectedText : style.text
        titleLabel.textColor = text
        detailLabel.textColor = style.secondary
        iconView.contentTintColor = tintsIcon ? text : nil
    }

    override func layout() {
        super.layout()
        let height = bounds.height
        var x = Self.inset
        if style.showIcons {
            iconView.frame = NSRect(x: x, y: (height - style.iconSize) / 2, width: style.iconSize, height: style.iconSize)
            x += style.iconSize + Self.inset
        }
        let available = max(0, bounds.width - x - Self.inset)
        var detailWidth: CGFloat = 0
        if !detailLabel.isHidden, let size = detailLabel.cell?.cellSize {
            detailWidth = min(ceil(size.width), available * 0.45)
            detailLabel.frame = NSRect(x: bounds.width - Self.inset - detailWidth, y: (height - size.height) / 2,
                                       width: detailWidth, height: size.height)
        }
        let titleHeight = titleLabel.intrinsicContentSize.height
        let gap: CGFloat = detailWidth > 0 ? 12 : 0
        titleLabel.frame = NSRect(x: x, y: (height - titleHeight) / 2, width: max(0, available - detailWidth - gap),
                                  height: titleHeight)
    }
}

extension NSColor {
    convenience init(_ rgb: RGB, alpha: Double = 1) {
        self.init(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: alpha)
    }
}

extension NSFont {
    /// "system" is the system font, which also stands in for a face that is not installed.
    static func named(_ name: String, size: CGFloat) -> NSFont {
        name == "system" ? .systemFont(ofSize: size) : NSFont(name: name, size: size) ?? .systemFont(ofSize: size)
    }

    var lineHeight: CGFloat { ceil(NSLayoutManager().defaultLineHeight(for: self)) }
}
