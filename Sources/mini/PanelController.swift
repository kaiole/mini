import AppKit
import MiniCore

/// The panel: its query, results, selection and message line.
@MainActor
final class PanelController: NSObject, NSTextFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    /// keyboard and command give focus back to the app before mini. After clickAway and activation it
    /// is with what the user clicked or the action opened.
    enum Dismissal { case keyboard, clickAway, activation, command }

    var search: (String) -> [Entry] = { _ in [] }
    var activate: (Entry, String) -> Void = { _, _ in }
    var standingMessage: () -> String? = { nil }
    var returnFocus: () -> Void = {}
    var opened: () -> Void = {}
    var confirmed: (Entry, PowerCommand, String) -> Void = { _, _, _ in }

    private let panel: LauncherPanel
    private let frame = FlippedView()
    private let blur = NSVisualEffectView()
    private let tint = NSView()
    private let input = PanelInput()
    private var field: NSTextField { input.field }
    private let message = NSTextField(wrappingLabelWithString: "")
    private let scroll = ResultsScrollView()
    private let table = NSTableView()
    private let icons: IconCache

    private var theme = Theme()
    private var maxResults = 6
    private var style = RowStyle()
    private var resultTextHeight: CGFloat = 0
    private var rows: [ResultRow] = []
    private var actionError: String?
    private var confirming: (entry: Entry, command: PowerCommand, gate: ReturnConfirmation)?
    private var screen: NSScreen?
    private var dismissing = false

    var isVisible: Bool { panel.isVisible }

    init(icons: IconCache, panel: LauncherPanel = LauncherPanel()) {
        self.panel = panel
        self.icons = icons
        super.init()
        panel.contentView = frame
        panel.delegate = self
        panel.key = { [unowned self] event in self.handleKey(event) }

        frame.wantsLayer = true
        frame.layer?.masksToBounds = true
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        tint.wantsLayer = true

        field.delegate = self

        message.isSelectable = false
        message.maximumNumberOfLines = 3
        message.cell?.truncatesLastVisibleLine = true

        let column = NSTableColumn(identifier: ResultCell.identifier)
        table.addTableColumn(column)
        table.headerView = nil
        table.style = .plain
        table.backgroundColor = .clear
        table.intercellSpacing = .zero
        table.gridStyleMask = []
        table.focusRingType = .none
        table.refusesFirstResponder = true
        table.allowsEmptySelection = true
        table.allowsMultipleSelection = false
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(rowDoubleClicked)

        scroll.documentView = table
        scroll.drawsBackground = false
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsetsZero

        for view in [blur, tint, input, message, scroll] { frame.addSubview(view) }
    }

    // MARK: Theme

    func apply(theme: Theme, maxResults: Int) {
        self.theme = theme
        self.maxResults = maxResults
        let window = theme.window
        frame.layer?.borderColor = NSColor(window.borderColor).cgColor
        tint.layer?.backgroundColor = NSColor(window.background, alpha: window.opacity).cgColor
        blur.isHidden = !window.blur
        if !window.blur { blur.maskImage = nil }
        panel.hasShadow = window.shadow

        input.apply(theme)
        let results = theme.results
        scroll.apply(results.scrollbar)

        let selection = theme.selection
        let resultsFont = NSFont.named(results.font, size: results.fontSize, weight: results.fontWeight)
        resultTextHeight = resultsFont.lineHeight
        let iconSize = min(results.iconSize, window.width / 3)
        let contentHeight = max(resultTextHeight, results.showIcons ? iconSize : 0) + 4
        let border = min(selection.borderWidth, max(results.rowHeight, contentHeight) / 2)
        style = RowStyle(
            titleFont: resultsFont,
            detailFont: .named(results.font, size: results.fontSize * 0.85, weight: results.fontWeight),
            text: NSColor(results.textColor),
            secondary: NSColor(results.secondaryColor),
            selectedText: NSColor(selection.textColor),
            selectionFill: NSColor(selection.background),
            selectionRadius: selection.cornerRadius,
            iconSize: iconSize,
            showIcons: results.showIcons,
            selectedSecondary: NSColor(selection.secondaryColor ?? results.secondaryColor),
            selectionBorderWidth: border,
            selectionBorderColor: NSColor(selection.borderColor),
            padding: results.padding + border,
            iconSpacing: results.iconSpacing)
        message.font = resultsFont
        message.textColor = NSColor(results.secondaryColor)
        icons.setSize(iconSize)
    }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    // MARK: Showing and dismissing

    func toggle() {
        if panel.isVisible { dismiss(.keyboard) } else { show() }
    }

    func show() {
        if panel.isVisible {
            panel.makeKeyAndOrderFront(nil)
            return
        }
        let pointer = NSEvent.mouseLocation
        screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main
        actionError = nil
        rows = []
        table.reloadData()
        layout()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(field)
        input.updateEditor()
        opened()
    }

    func dismiss(_ reason: Dismissal) {
        guard panel.isVisible, !dismissing else { return }
        dismissing = true
        defer { dismissing = false }
        field.stringValue = ""
        rows = []
        actionError = nil
        confirming = nil
        table.reloadData()
        panel.orderOut(nil)
        if reason == .keyboard || reason == .command { returnFocus() }
    }

    /// Shows the panel again with the query of an action that could not start, and why.
    func showFailure(query: String, message text: String) {
        show()
        field.stringValue = query
        (panel.fieldEditor(false, for: field) as? NSTextView)?.moveToEndOfDocument(nil)
        queryChanged()
        showActionError(text)
    }

    func showDiscoveryError(_ text: String) {
        guard panel.isVisible, actionError == nil else { return }
        showActionError(text)
    }

    func showActionError(_ text: String) {
        actionError = text
        layoutMessage()
    }

    /// Keep the selection on the same entry across reloads, even if it moves.
    func refresh() {
        guard panel.isVisible else { return }
        reloadResults(selecting: selectedIndex.map { rows[$0].entry.id })
        if let editor = field.currentEditor() {
            input.layoutSubtreeIfNeeded()
            editor.scrollRangeToVisible(editor.selectedRange)
        }
    }

    func iconLoaded(_ icon: Icon) {
        guard panel.isVisible else { return }
        let changed = IndexSet(rows.indices.filter { rows[$0].entry.icon == icon })
        if !changed.isEmpty { table.reloadData(forRowIndexes: changed, columnIndexes: [0]) }
    }

    func windowDidResignKey(_ notification: Notification) {
        dismiss(.clickAway)
    }

    // MARK: Query and selection

    func controlTextDidChange(_ notification: Notification) {
        queryChanged()
    }

    private func queryChanged() {
        actionError = nil
        confirming = nil
        reloadResults(selecting: nil)
    }

    private func reloadResults(selecting id: String?) {
        rows = ResultRow.rows(for: search(field.stringValue), showCategory: theme.results.showCategory)
        table.reloadData()
        // Scrolling to the selection needs the new viewport if the list shrank.
        layout()
        let index = id.flatMap { id in rows.firstIndex { $0.entry.id == id } }
        select(index ?? rows.indices.first)
    }

    private var selectedIndex: Int? {
        let row = table.selectedRow
        return row >= 0 && row < rows.count ? row : nil
    }

    private func select(_ index: Int?) {
        guard let index, !scroll.isHidden else {
            table.deselectAll(nil)
            return
        }
        table.selectRowIndexes([index], byExtendingSelection: false)
        table.scrollRowToVisible(index)
    }

    private func move(_ delta: Int) {
        guard !rows.isEmpty else { return }
        select(min(max((selectedIndex ?? 0) + delta, 0), rows.count - 1))
    }

    private func activateSelection() {
        guard !scroll.isHidden, let index = selectedIndex else { return }
        activate(rows[index].entry, field.stringValue)
    }

    @objc private func rowDoubleClicked() {
        guard table.clickedRow >= 0 else { return }
        select(table.clickedRow)
        activateSelection()
    }

    // MARK: Keys

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveUp(_:)): move(-1)
        case #selector(NSResponder.moveDown(_:)): move(1)
        case #selector(NSResponder.insertNewline(_:)): activateSelection()
        case #selector(NSResponder.cancelOperation(_:)): dismiss(.keyboard)
        default: return false
        }
        return true
    }

    /// Asks for the Return that confirms command, in the message line.
    func askConfirmation(_ entry: Entry, _ command: PowerCommand) {
        let returnHeld = NSApp.currentEvent.map { $0.type == .keyDown && Self.isReturn($0) } ?? false
        confirming = (entry, command, ReturnConfirmation(returnHeld: returnHeld))
        layoutMessage()
    }

    private static func isReturn(_ event: NSEvent) -> Bool {
        event.keyCode == 36 || event.keyCode == 76
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        if confirming != nil { return handleConfirmationKey(event) }
        return event.type == .keyDown && (handleSelectionKey(event) || handleEditingKey(event))
    }

    /// While a confirmation is asked for, Return confirms and Escape cancels; any other key
    /// cancels and goes on to the field.
    private func handleConfirmationKey(_ event: NSEvent) -> Bool {
        guard var current = confirming else { return false }
        if Self.isReturn(event) {
            let key: ReturnConfirmation.Key = event.type == .keyDown ? .returnDown(isRepeat: event.isARepeat) : .returnUp
            let confirms = current.gate.handle(key)
            confirming = current
            if confirms {
                let query = field.stringValue
                dismiss(.command)
                confirmed(current.entry, current.command, query)
            }
            return true
        }
        guard event.type == .keyDown else { return false }
        confirming = nil
        layoutMessage()
        return event.keyCode == 53
    }

    /// ctrl+P and ctrl+N move the selection whatever the user's key bindings say, except while an
    /// input method is composing.
    private func handleSelectionKey(_ event: NSEvent) -> Bool {
        guard event.chordModifiers == .control,
              (panel.fieldEditor(false, for: field) as? NSTextView)?.hasMarkedText() != true else { return false }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "p": move(-1)
        case "n": move(1)
        default: return false
        }
        return true
    }

    /// Cut, copy, paste, select all, undo and redo. AppKit sends a field these keys only as the key
    /// equivalents of an Edit menu, and mini has no menu.
    private func handleEditingKey(_ event: NSEvent) -> Bool {
        // With cmd held, characters is the letter a menu would match, on layouts that type other
        // letters too.
        let key = event.characters?.lowercased()
        let action: Selector? = if event.chordModifiers == [.command, .shift], key == "z" {
            Selector(("redo:"))
        } else if event.chordModifiers == .command {
            switch key {
            case "x": #selector(NSText.cut(_:))
            case "c": #selector(NSText.copy(_:))
            case "v": #selector(NSText.paste(_:))
            case "a": #selector(NSText.selectAll(_:))
            case "z": Selector(("undo:"))
            default: nil
            }
        } else {
            nil
        }
        guard let action else { return false }
        return panel.firstResponder?.tryToPerform(action, with: nil) ?? false
    }

    // MARK: Table

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let view = SelectionRowView()
        view.style = style
        return view
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = tableView.makeView(withIdentifier: ResultCell.identifier, owner: nil) as? ResultCell ?? ResultCell()
        let entry = rows[row].entry
        let icon: NSImage?
        switch entry.icon {
        case .file, .settings:
            icon = style.showIcons ? icons.image(for: entry.icon) : nil
        case .symbol(let name):
            icon = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: style.iconSize * 0.7, weight: .regular))
        }
        cell.configure(row: rows[row], icon: icon, style: style, selected: tableView.isRowSelected(row))
        return cell
    }

    // MARK: Layout

    private func layoutMessage() {
        layout()
        if let index = selectedIndex { table.scrollRowToVisible(index) }
    }

    private func layout() {
        guard let screen = screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let window = theme.window
        let width = min(window.width, visible.width)
        let inset = PanelPlacement.inset(for: window, visible: visible)
        frame.layer?.borderWidth = min(window.borderWidth, inset)
        let inner = width - 2 * inset
        let text = confirming?.command.question ?? actionError ?? standingMessage()
        message.isHidden = text == nil
        var messageHeight: CGFloat = 0
        if let text {
            message.stringValue = text
            let bounds = NSRect(x: 0, y: 0, width: inner, height: 1000)
            messageHeight = ceil(message.cell?.cellSize(forBounds: bounds).height ?? 0)
        }

        let minimumRowHeight = style.minimumHeight(for: inner, textHeight: resultTextHeight)
        style.rowHeight = max(theme.results.rowHeight, minimumRowHeight)
        let placement = PanelPlacement(visible: visible, position: window.position,
                                       fixedHeight: 2 * inset + messageHeight,
                                       input: input.minimumHeight...input.height,
                                       margin: theme.input.marginBottom, hasMessage: text != nil,
                                       rowHeight: minimumRowHeight...style.rowHeight, spacing: theme.results.spacing,
                                       rowCount: min(rows.count, maxResults), scale: screen.backingScaleFactor)
        let visibleRows = placement.visibleRows
        let rowPitch = placement.rowPitch
        input.frame = NSRect(x: inset, y: inset, width: inner, height: placement.inputHeight)
        var y = input.frame.maxY
        if text != nil || visibleRows > 0 { y += placement.margin }
        if text != nil {
            y += placement.spacing
            message.frame = NSRect(x: inset, y: y, width: inner, height: messageHeight)
            y += messageHeight
        }
        if visibleRows > 0 {
            y += placement.spacing / 2
            if table.rowHeight != rowPitch { table.rowHeight = rowPitch }
            scroll.frame = NSRect(x: inset, y: y, width: inner, height: CGFloat(visibleRows) * rowPitch)
            table.tableColumns.first?.width = scroll.contentSize.width
            y += CGFloat(visibleRows) * rowPitch
            scroll.isHidden = false
        } else {
            scroll.isHidden = true
        }

        let height = ceil(y + inset)
        let radius: CGFloat = min(window.cornerRadius, width / 2, height / 2)
        if window.blur && (blur.maskImage == nil || frame.layer?.cornerRadius != radius) {
            blur.maskImage = Self.roundedMask(radius: radius)
        }
        frame.layer?.cornerRadius = radius
        panel.setFrame(NSRect(x: visible.midX - width / 2, y: placement.top - height, width: width, height: height), display: true)
        blur.frame = frame.bounds
        tint.frame = frame.bounds
        panel.invalidateShadow()
    }
}

struct PanelPlacement {
    let top: CGFloat
    let inputHeight: CGFloat
    let margin: CGFloat
    let visibleRows: Int
    let spacing: CGFloat
    let rowPitch: CGFloat

    static func inset(for window: Theme.Window, visible: NSRect) -> CGFloat {
        min(window.borderWidth + window.padding, min(window.width, visible.width, visible.height) / 6)
    }

    init(visible: NSRect, position: CGFloat, fixedHeight: CGFloat, input: ClosedRange<CGFloat>,
         margin: CGFloat, hasMessage: Bool, rowHeight: ClosedRange<CGFloat>, spacing: CGFloat,
         rowCount: Int, scale: CGFloat = 1) {
        let available = max(0, visible.height - fixedHeight)
        // NSTableView aligns row heights to backing pixels. Fit the same pitch in the viewport.
        let rowRoom = max(0, floor((available - input.lowerBound) * scale) / scale)
        let fitsRow = rowRoom >= rowHeight.lowerBound
        let height = min(ceil(rowHeight.upperBound * scale) / scale, rowRoom)
        // Each row contains two half gaps. The first has another half gap above it.
        let gaps: CGFloat = hasMessage ? 2.5 : 1.5
        self.spacing = min(round(spacing * scale), floor((rowRoom - height) * scale / gaps)) / scale
        rowPitch = height + self.spacing
        let rowGap = self.spacing / 2
        let messageGap = hasMessage ? self.spacing : 0
        let inputRoom = available - messageGap - (fitsRow ? rowGap + rowPitch : 0)
        inputHeight = min(input.upperBound, inputRoom)
        self.margin = fitsRow || hasMessage ? min(margin, max(0, inputRoom - inputHeight)) : 0
        let base = fixedHeight + messageGap + inputHeight + self.margin
        let minimum = fitsRow ? base + rowGap + rowPitch : base
        let room = min(visible.height, max(visible.height * (1 - position), minimum))
        top = ceil(visible.minY + room)
        var count = fitsRow ? rowCount : 0
        while count > 1 && base + rowGap + CGFloat(count) * rowPitch > room { count -= 1 }
        visibleRows = count
    }
}

private final class ResultsScrollView: NSScrollView {
    // AppKit sets this style again when the scroll bar preference or pointing device changes.
    private var systemStyle: NSScroller.Style = .overlay

    override var scrollerStyle: NSScroller.Style {
        get { super.scrollerStyle }
        set {
            systemStyle = newValue
            if scrollerKnobStyle == .default { super.scrollerStyle = newValue }
        }
    }

    func apply(_ scrollbar: Theme.Scrollbar) {
        let knob: NSScroller.KnobStyle = switch scrollbar {
        case .system, .hidden: .default
        case .light: .light
        case .dark: .dark
        }
        hasVerticalScroller = scrollbar != .hidden
        // Legacy scrollers ignore the knob style.
        super.scrollerStyle = knob == .default ? systemStyle : .overlay
        scrollerKnobStyle = knob
    }
}

private extension NSEvent {
    /// The modifiers held with the key, without the ones a key brings itself.
    var chordModifiers: ModifierFlags {
        modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .function, .numericPad])
    }
}
