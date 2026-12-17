import AppKit
import MiniCore

/// The panel: its query, results, selection and message line.
@MainActor
final class PanelController: NSObject, NSTextFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    /// keyboard and command give focus back to the app before mini. After clickAway and activation it
    /// is with what the user clicked or the action opened.
    enum Dismissal { case keyboard, clickAway, activation, command }

    private struct Row {
        let entry: Entry
        let detail: String?
    }

    var search: (String) -> [Entry] = { _ in [] }
    var activate: (Entry, String) -> Void = { _, _ in }
    var standingMessage: () -> String? = { nil }
    var returnFocus: () -> Void = {}
    var opened: () -> Void = {}
    var confirmed: (Entry, PowerCommand, String) -> Void = { _, _, _ in }

    private let panel = LauncherPanel()
    private let frame = FlippedView()
    private let blur = NSVisualEffectView()
    private let tint = NSView()
    private let searchIcon = NSImageView()
    private let field = NSTextField()
    private let message = NSTextField(wrappingLabelWithString: "")
    private let scroll = NSScrollView()
    private let table = NSTableView()
    private let icons: IconCache

    private var theme = Theme()
    private var maxResults = 6
    private var style = RowStyle()
    private var inputFont = NSFont.systemFont(ofSize: 24)
    private var inputHeight: CGFloat = 56
    private var rowPitch: CGFloat = 48
    private var rows: [Row] = []
    private var actionError: String?
    private var confirming: (entry: Entry, command: PowerCommand, gate: ReturnConfirmation)?
    private var screen: NSScreen?
    private var dismissing = false

    var isVisible: Bool { panel.isVisible }

    init(icons: IconCache) {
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

        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.cell?.wraps = false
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
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsetsZero

        for view in [blur, tint, searchIcon, field, message, scroll] { frame.addSubview(view) }
    }

    // MARK: Theme

    func apply(theme: Theme, maxResults: Int) {
        self.theme = theme
        self.maxResults = maxResults
        let window = theme.window
        frame.layer?.cornerRadius = window.cornerRadius
        frame.layer?.borderWidth = window.borderWidth
        frame.layer?.borderColor = NSColor(window.borderColor).cgColor
        tint.layer?.backgroundColor = NSColor(window.background, alpha: window.opacity).cgColor
        blur.isHidden = !window.blur
        blur.maskImage = Self.roundedMask(radius: window.cornerRadius)
        panel.hasShadow = window.shadow

        inputFont = .named(theme.input.font, size: theme.input.fontSize)
        inputHeight = max(theme.input.height, inputFont.lineHeight + 4)
        field.font = inputFont
        field.textColor = NSColor(theme.input.textColor)
        field.placeholderAttributedString = NSAttributedString(string: theme.input.placeholder, attributes: [
            .font: inputFont, .foregroundColor: NSColor(theme.results.secondaryColor),
        ])
        searchIcon.isHidden = !theme.input.showIcon
        searchIcon.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: theme.input.fontSize * 0.8, weight: .regular))
        searchIcon.contentTintColor = NSColor(theme.input.textColor)

        let results = theme.results
        let resultsFont = NSFont.named(results.font, size: results.fontSize)
        style = RowStyle(
            titleFont: resultsFont,
            detailFont: .named(results.font, size: results.fontSize * 0.85),
            text: NSColor(results.textColor),
            secondary: NSColor(results.secondaryColor),
            selectedText: NSColor(theme.selection.textColor),
            selectionFill: NSColor(theme.selection.background),
            selectionRadius: theme.selection.cornerRadius,
            spacing: results.spacing,
            iconSize: results.iconSize,
            showIcons: results.showIcons)
        let rowHeight = max(results.rowHeight, resultsFont.lineHeight + 4, results.showIcons ? results.iconSize + 4 : 0)
        rowPitch = rowHeight + results.spacing
        table.rowHeight = rowPitch
        message.font = resultsFont
        message.textColor = NSColor(results.secondaryColor)
        icons.setSize(results.iconSize)

        if panel.isVisible {
            replaceRows(makeRows(rows.map(\.entry)))
            layout()
        }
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
        (panel.fieldEditor(false, for: field) as? NSTextView)?.insertionPointColor = NSColor(theme.input.textColor)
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

    func showActionError(_ text: String) {
        actionError = text
        layout()
    }

    /// Runs the search again after the catalog, the configuration or the theme changed.
    func refresh() {
        guard panel.isVisible else { return }
        replaceRows(makeRows(search(field.stringValue)))
        layout()
    }

    func iconLoaded(_ path: String) {
        guard panel.isVisible else { return }
        let changed = IndexSet(rows.indices.filter { rows[$0].entry.icon == .file(path) })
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
        rows = makeRows(search(field.stringValue))
        table.reloadData()
        select(rows.isEmpty ? nil : 0)
        layout()
    }

    private func makeRows(_ entries: [Entry]) -> [Row] {
        var titles: [String: Int] = [:]
        for entry in entries { titles[entry.title, default: 0] += 1 }
        return entries.map { entry in
            let detail: String? = if entry.alwaysShowsLocation {
                entry.location
            } else if titles[entry.title, default: 0] > 1 {
                entry.location ?? entry.category
            } else {
                theme.results.showCategory ? entry.category : nil
            }
            return Row(entry: entry, detail: detail)
        }
    }

    private var selectedIndex: Int? {
        let row = table.selectedRow
        return row >= 0 && row < rows.count ? row : nil
    }

    /// Shows replacement with the selection still on the entry it was on, wherever that entry is now.
    private func replaceRows(_ replacement: [Row]) {
        let selectedID = selectedIndex.map { rows[$0].entry.id }
        rows = replacement
        table.reloadData()
        select(rows.firstIndex { $0.entry.id == selectedID } ?? (rows.isEmpty ? nil : 0))
    }

    private func select(_ index: Int?) {
        guard let index else {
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
        guard let index = selectedIndex else { return }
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
        layout()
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
        layout()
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
        case .file(let path):
            icon = style.showIcons ? icons.icon(forFile: path) : nil
        case .symbol(let name):
            icon = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: style.iconSize * 0.7, weight: .regular))
        }
        cell.configure(title: entry.title, detail: rows[row].detail, icon: icon, tintsIcon: entry.icon.isSymbol,
                       style: style, selected: tableView.isRowSelected(row))
        return cell
    }

    // MARK: Layout

    /// Sizes the panel to its content, growing downwards from a fixed top in the upper third of the
    /// screen and staying within the visible screen.
    private func layout() {
        guard let screen = screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let window = theme.window
        let width = min(window.width, visible.width)
        let inset = window.borderWidth + window.padding
        let inner = max(0, width - 2 * inset)
        let spacing = theme.results.spacing
        var y = inset

        let iconWidth: CGFloat = theme.input.showIcon ? theme.input.fontSize : 0
        let iconGap: CGFloat = theme.input.showIcon ? 10 : 0
        searchIcon.frame = NSRect(x: inset, y: y + (inputHeight - iconWidth) / 2, width: iconWidth, height: iconWidth)
        let fieldHeight = inputFont.lineHeight + 2
        field.frame = NSRect(x: inset + iconWidth + iconGap, y: y + (inputHeight - fieldHeight) / 2,
                             width: max(0, inner - iconWidth - iconGap), height: fieldHeight)
        y += inputHeight

        if let text = confirming?.command.question ?? actionError ?? standingMessage() {
            message.stringValue = text
            message.isHidden = false
            let height = message.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: inner, height: 1000)).height ?? 0
            y += spacing
            message.frame = NSRect(x: inset, y: y, width: inner, height: ceil(height))
            y += ceil(height)
        } else {
            message.isHidden = true
        }

        let top = min(visible.maxY, visible.maxY - visible.height * 0.2)
        let room = top - visible.minY - y - inset - spacing / 2
        var visibleRows = min(rows.count, maxResults)
        while visibleRows > 0 && CGFloat(visibleRows) * rowPitch > room { visibleRows -= 1 }
        if visibleRows > 0 {
            y += spacing / 2
            scroll.frame = NSRect(x: inset, y: y, width: inner, height: CGFloat(visibleRows) * rowPitch)
            table.tableColumns.first?.width = inner
            y += CGFloat(visibleRows) * rowPitch
            scroll.isHidden = false
        } else {
            scroll.isHidden = true
        }

        let height = y + inset
        panel.setFrame(NSRect(x: visible.midX - width / 2, y: top - height, width: width, height: height), display: true)
        blur.frame = frame.bounds
        tint.frame = frame.bounds
        panel.invalidateShadow()
    }
}

private extension NSEvent {
    /// The modifiers held with the key, without the ones a key brings itself.
    var chordModifiers: ModifierFlags {
        modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .function, .numericPad])
    }
}

private extension Icon {
    var isSymbol: Bool {
        if case .symbol = self { true } else { false }
    }
}
