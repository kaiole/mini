import AppKit
import MiniCore

final class PanelInput: NSView {
    let field = NSTextField()
    private let icon = NSImageView()
    private let prompt = NSTextField(labelWithString: "")
    private var style = Theme().input
    private var fieldHeight: CGFloat = 0
    private(set) var height: CGFloat = 0
    var minimumHeight: CGFloat { fieldHeight + 2 }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        prompt.maximumNumberOfLines = 1
        prompt.lineBreakMode = .byTruncatingTail
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        for view in [icon, prompt, field] { addSubview(view) }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func apply(_ theme: Theme) {
        style = theme.input
        layer?.backgroundColor = NSColor(style.background).cgColor
        layer?.borderColor = NSColor(style.borderColor).cgColor
        layer?.cornerRadius = style.cornerRadius

        let font = NSFont.named(style.font, size: style.fontSize, weight: style.fontWeight)
        fieldHeight = font.lineHeight + 2
        style.borderWidth = min(style.borderWidth, max(style.height, minimumHeight) / 2)
        height = max(style.height, minimumHeight + 2 * style.borderWidth)
        field.font = font
        field.textColor = NSColor(style.textColor)
        field.placeholderAttributedString = NSAttributedString(string: style.placeholder, attributes: [
            .font: font, .foregroundColor: NSColor(style.placeholderColor ?? theme.results.secondaryColor),
        ])
        updateCursor()

        prompt.stringValue = style.prompt
        prompt.font = font
        prompt.textColor = NSColor(style.promptColor ?? style.textColor)
        prompt.isHidden = style.prompt.isEmpty
        icon.isHidden = !style.showIcon || !style.prompt.isEmpty
        icon.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: style.fontSize * 0.8, weight: .regular))
        icon.contentTintColor = prompt.textColor
        needsLayout = true
    }

    func updateCursor() {
        (field.currentEditor() as? NSTextView)?.insertionPointColor = NSColor(style.cursorColor ?? style.textColor)
    }

    override func layout() {
        super.layout()
        let maxInset = max(0, bounds.width / 2 - style.fontSize)
        let border = min(style.borderWidth, maxInset, max(0, (bounds.height - minimumHeight) / 2))
        layer?.borderWidth = border
        let inset = min(border + style.padding, maxInset)
        let available = max(0, bounds.width - 2 * inset)
        let y = (bounds.height - fieldHeight) / 2
        var prefix: CGFloat = 0
        if !prompt.isHidden || !icon.isHidden {
            let desired = prompt.isHidden ? style.fontSize : ceil(prompt.intrinsicContentSize.width)
            let gap = min(style.promptSpacing, available / 4)
            let width = min(desired, available / 2 - gap)
            prefix = width + gap
            if prompt.isHidden {
                icon.frame = NSRect(x: inset, y: (bounds.height - width) / 2, width: width, height: width)
            } else {
                prompt.frame = NSRect(x: inset, y: y, width: width, height: fieldHeight)
            }
        }
        field.frame = NSRect(x: inset + prefix, y: y, width: available - prefix, height: fieldHeight)
    }
}
