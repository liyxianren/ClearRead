import Cocoa

enum LibraryTab: Int {
    case bookshelf = 0
    case chapters = 1
    case search = 2
}

final class LibraryPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        orderOut(nil)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc
            orderOut(nil)
            return
        }
        super.keyDown(with: event)
    }
}

final class LibraryPanelController {
    let panel: LibraryPanel
    private let rootVC: LibraryRootViewController

    init(readerController: ReaderWindowController) {
        rootVC = LibraryRootViewController(readerController: readerController)

        let rect = NSRect(x: 0, y: 0, width: 370, height: 480)
        panel = LibraryPanel(
            contentRect: rect,
            styleMask: [.titled, .closable, .resizable, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        panel.title = "ClearRead · 阅读助手"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.minSize = NSSize(width: 310, height: 340)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.contentViewController = rootVC
    }

    var onImportFiles: (() -> Void)? {
        get { rootVC.onImportFiles }
        set { rootVC.onImportFiles = newValue }
    }

    var onFilesDropped: (([URL]) -> Void)? {
        get { rootVC.onFilesDropped }
        set { rootVC.onFilesDropped = newValue }
    }

    func show(tab: LibraryTab, relativeTo readerWindow: NSWindow) {
        if !panel.isVisible {
            positionNextTo(readerWindow)
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        rootVC.selectTab(tab)
    }

    func hide() {
        panel.orderOut(nil)
    }

    func refreshAll() {
        rootVC.refreshAll()
    }

    private func positionNextTo(_ readerWindow: NSWindow) {
        let readerFrame = readerWindow.frame
        let screenFrame = (readerWindow.screen ?? NSScreen.main)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let pw = panel.frame.width
        let ph = panel.frame.height
        let gap: CGFloat = 14

        var x = readerFrame.maxX + gap
        if x + pw > screenFrame.maxX {
            x = readerFrame.minX - pw - gap
        }
        if x < screenFrame.minX {
            x = min(max(screenFrame.midX - pw / 2, screenFrame.minX + 10), screenFrame.maxX - pw - 10)
        }

        var y = readerFrame.maxY - ph
        y = min(max(y, screenFrame.minY + 20), screenFrame.maxY - ph - 20)

        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

final class LibraryRootViewController: NSViewController {
    weak var readerController: ReaderWindowController?

    var onImportFiles: (() -> Void)? {
        didSet { bookshelfVC.onImportFiles = onImportFiles }
    }

    var onFilesDropped: (([URL]) -> Void)? {
        didSet { bookshelfVC.onFilesDropped = onFilesDropped }
    }

    private let segmented = NSSegmentedControl(labels: ["书架", "目录", "全文搜索"], trackingMode: .selectOne, target: nil, action: nil)
    private let contentContainer = NSView()

    private let bookshelfVC = BookshelfTabViewController()
    private let chaptersVC = ChaptersTabViewController()
    private let searchVC = FullTextSearchTabViewController()
    private var activeChild: NSViewController?

    init(readerController: ReaderWindowController) {
        self.readerController = readerController
        super.init(nibName: nil, bundle: nil)
        bookshelfVC.readerController = readerController
        chaptersVC.readerController = readerController
        searchVC.readerController = readerController
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let effect = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 370, height: 480))
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        view = effect

        segmented.segmentStyle = .rounded
        segmented.selectedSegment = 0
        segmented.target = self
        segmented.action = #selector(handleTabChange)
        segmented.translatesAutoresizingMaskIntoConstraints = false

        contentContainer.translatesAutoresizingMaskIntoConstraints = false

        effect.addSubview(segmented)
        effect.addSubview(contentContainer)

        NSLayoutConstraint.activate([
            segmented.topAnchor.constraint(equalTo: effect.topAnchor, constant: 12),
            segmented.leadingAnchor.constraint(equalTo: effect.leadingAnchor, constant: 12),
            segmented.trailingAnchor.constraint(equalTo: effect.trailingAnchor, constant: -12),

            contentContainer.topAnchor.constraint(equalTo: segmented.bottomAnchor, constant: 10),
            contentContainer.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: effect.bottomAnchor)
        ])

        bookshelfVC.onSelectBook = { [weak self] url in
            self?.readerController?.openFile(url: url)
            self?.refreshAll()
        }
        chaptersVC.onSelectChapter = { [weak self] index in
            self?.readerController?.jumpToChapter(index)
            self?.chaptersVC.reloadChapters(scrollToCurrent: false)
        }
        searchVC.onSelectHit = { [weak self] hit in
            self?.readerController?.jumpToChapter(hit.chapterIndex, highlightUTF16Range: hit.utf16Range)
        }

        selectTab(.bookshelf)
    }

    func selectTab(_ tab: LibraryTab) {
        segmented.selectedSegment = tab.rawValue
        let targetVC: NSViewController
        switch tab {
        case .bookshelf: targetVC = bookshelfVC
        case .chapters:  targetVC = chaptersVC
        case .search:    targetVC = searchVC
        }

        if activeChild !== targetVC {
            activeChild?.view.removeFromSuperview()
            activeChild?.removeFromParent()

            addChild(targetVC)
            targetVC.view.frame = contentContainer.bounds
            targetVC.view.autoresizingMask = [.width, .height]
            contentContainer.addSubview(targetVC.view)
            activeChild = targetVC
        }

        switch tab {
        case .bookshelf:
            bookshelfVC.reloadBooks()
        case .chapters:
            chaptersVC.reloadChapters(scrollToCurrent: true)
        case .search:
            searchVC.focusSearchField()
        }
    }

    func refreshAll() {
        bookshelfVC.reloadBooks()
        chaptersVC.reloadChapters(scrollToCurrent: false)
        searchVC.handleDocumentUpdated()
    }

    @objc private func handleTabChange() {
        if let tab = LibraryTab(rawValue: segmented.selectedSegment) {
            selectTab(tab)
        }
    }
}

// MARK: - Drag-drop helper container for Bookshelf

final class BookshelfDropView: NSView {
    var onFilesDropped: (([URL]) -> Void)?
    private var highlighted = false {
        didSet { needsDisplay = true }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if highlighted {
            let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 4, dy: 4), xRadius: 8, yRadius: 8)
            path.lineWidth = 2
            NSColor.controlAccentColor.withAlphaComponent(0.75).setStroke()
            path.stroke()
        }
    }

    private func validTextURLs(from sender: NSDraggingInfo) -> [URL] {
        guard let urls = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] else {
            return []
        }
        return urls.filter { url in
            let ext = url.pathExtension.lowercased()
            return ext == "txt" || ext == "md" || ext == "text" || ext == "log"
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let urls = validTextURLs(from: sender)
        if !urls.isEmpty {
            highlighted = true
            return .copy
        }
        return []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        highlighted = false
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        highlighted = false
        let urls = validTextURLs(from: sender)
        if !urls.isEmpty {
            onFilesDropped?(urls)
            return true
        }
        return false
    }
}

// MARK: - Tab 1: Bookshelf

final class BookshelfTabViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    weak var readerController: ReaderWindowController?
    var onImportFiles: (() -> Void)?
    var onFilesDropped: (([URL]) -> Void)?
    var onSelectBook: ((URL) -> Void)?

    private let tableView = NSTableView()
    private let emptyLabel = NSTextField(labelWithString: "书架还是空的\n点击上方「导入 TXT」或直接把 .txt 文件拖到这里")
    private var items: [BookshelfItem] = []

    override func loadView() {
        let dropRoot = BookshelfDropView(frame: NSRect(x: 0, y: 0, width: 370, height: 430))
        dropRoot.onFilesDropped = { [weak self] urls in
            self?.onFilesDropped?(urls)
        }
        view = dropRoot

        let importBtn = NSButton(title: "+ 导入 TXT（支持多选）", target: self, action: #selector(handleImport))
        importBtn.bezelStyle = .rounded
        importBtn.controlSize = .small
        importBtn.translatesAutoresizingMaskIntoConstraints = false

        let hint = NSTextField(labelWithString: "可拖入 .txt 文件")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .tertiaryLabelColor
        hint.translatesAutoresizingMaskIntoConstraints = false

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("book"))
        col.resizingMask = .autoresizingMask
        tableView.addTableColumn(col)
        tableView.headerView = nil
        tableView.rowHeight = 52
        tableView.backgroundColor = .clear
        tableView.usesAlternatingRowBackgroundColors = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(handleRowClick)
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "打开阅读", action: #selector(contextOpenBook), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "在访达中显示", action: #selector(contextRevealInFinder), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "从书架移出", action: #selector(contextRemoveBook), keyEquivalent: ""))
        tableView.menu = menu

        scroll.documentView = tableView

        emptyLabel.alignment = .center
        emptyLabel.font = .systemFont(ofSize: 12)
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.maximumNumberOfLines = 3
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false

        dropRoot.addSubview(importBtn)
        dropRoot.addSubview(hint)
        dropRoot.addSubview(scroll)
        dropRoot.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            importBtn.topAnchor.constraint(equalTo: dropRoot.topAnchor, constant: 2),
            importBtn.leadingAnchor.constraint(equalTo: dropRoot.leadingAnchor, constant: 12),

            hint.centerYAnchor.constraint(equalTo: importBtn.centerYAnchor),
            hint.trailingAnchor.constraint(equalTo: dropRoot.trailingAnchor, constant: -14),

            scroll.topAnchor.constraint(equalTo: importBtn.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: dropRoot.leadingAnchor, constant: 6),
            scroll.trailingAnchor.constraint(equalTo: dropRoot.trailingAnchor, constant: -6),
            scroll.bottomAnchor.constraint(equalTo: dropRoot.bottomAnchor, constant: -8),

            emptyLabel.centerXAnchor.constraint(equalTo: scroll.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: scroll.centerYAnchor),
            emptyLabel.widthAnchor.constraint(lessThanOrEqualTo: scroll.widthAnchor, constant: -30)
        ])
    }

    func reloadBooks() {
        items = ReaderSettings.shared.bookshelf
        emptyLabel.isHidden = !items.isEmpty
        tableView.reloadData()
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        items.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let item = items[row]
        let isCurrent = item.filePath == readerController?.document.filePath
        let exists = FileManager.default.fileExists(atPath: item.filePath)

        let cell = NSTableCellView()

        let titleField = NSTextField(labelWithString: isCurrent ? "▶ \(item.title)" : item.title)
        titleField.font = .systemFont(ofSize: 13, weight: isCurrent ? .semibold : .medium)
        titleField.textColor = !exists ? .systemOrange : (isCurrent ? .controlAccentColor : .labelColor)
        titleField.lineBreakMode = .byTruncatingMiddle
        titleField.translatesAutoresizingMaskIntoConstraints = false

        let pct = String(format: "%.1f%%", item.progressPercent)
        let subtitleText: String
        if !exists {
            subtitleText = "原文件已移动或删除 · 右键可移出书架"
        } else if item.chapterCount > 1 {
            subtitleText = "\(item.lastChapterTitle) · \(pct) · 共\(item.chapterCount)章"
        } else {
            subtitleText = "进度 \(pct)"
        }
        let subField = NSTextField(labelWithString: subtitleText)
        subField.font = .systemFont(ofSize: 11)
        subField.textColor = .secondaryLabelColor
        subField.lineBreakMode = .byTruncatingTail
        subField.translatesAutoresizingMaskIntoConstraints = false

        let removeBtn = NSButton(title: "✕", target: self, action: #selector(handleInlineRemove(_:)))
        removeBtn.isBordered = false
        removeBtn.font = .systemFont(ofSize: 11, weight: .medium)
        removeBtn.contentTintColor = .tertiaryLabelColor
        removeBtn.toolTip = "从书架移出（不删除原文件）"
        removeBtn.tag = row
        removeBtn.translatesAutoresizingMaskIntoConstraints = false

        cell.addSubview(titleField)
        cell.addSubview(subField)
        cell.addSubview(removeBtn)

        NSLayoutConstraint.activate([
            removeBtn.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
            removeBtn.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            removeBtn.widthAnchor.constraint(equalToConstant: 22),

            titleField.topAnchor.constraint(equalTo: cell.topAnchor, constant: 7),
            titleField.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 10),
            titleField.trailingAnchor.constraint(equalTo: removeBtn.leadingAnchor, constant: -6),

            subField.topAnchor.constraint(equalTo: titleField.bottomAnchor, constant: 3),
            subField.leadingAnchor.constraint(equalTo: titleField.leadingAnchor),
            subField.trailingAnchor.constraint(equalTo: titleField.trailingAnchor)
        ])

        return cell
    }

    @objc private func handleImport() {
        onImportFiles?()
    }

    @objc private func handleRowClick() {
        let row = tableView.clickedRow
        guard row >= 0 && row < items.count else { return }
        openItem(items[row])
    }

    @objc private func handleInlineRemove(_ sender: NSButton) {
        let row = sender.tag
        guard row >= 0 && row < items.count else { return }
        ReaderSettings.shared.removeFromBookshelf(filePath: items[row].filePath)
        reloadBooks()
    }

    @objc private func contextOpenBook() {
        let row = tableView.clickedRow
        guard row >= 0 && row < items.count else { return }
        openItem(items[row])
    }

    @objc private func contextRevealInFinder() {
        let row = tableView.clickedRow
        guard row >= 0 && row < items.count else { return }
        let url = URL(fileURLWithPath: items[row].filePath)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    @objc private func contextRemoveBook() {
        let row = tableView.clickedRow
        guard row >= 0 && row < items.count else { return }
        ReaderSettings.shared.removeFromBookshelf(filePath: items[row].filePath)
        reloadBooks()
    }

    private func openItem(_ item: BookshelfItem) {
        let url = URL(fileURLWithPath: item.filePath)
        if !FileManager.default.fileExists(atPath: item.filePath) {
            let alert = NSAlert()
            alert.messageText = "找不到原文件"
            alert.informativeText = "文件可能已被移动或删除：\n\(item.filePath)"
            alert.addButton(withTitle: "从书架移出")
            alert.addButton(withTitle: "取消")
            if alert.runModal() == .alertFirstButtonReturn {
                ReaderSettings.shared.removeFromBookshelf(filePath: item.filePath)
                reloadBooks()
            }
            return
        }
        onSelectBook?(url)
    }
}

// MARK: - Tab 2: Chapters (TOC)

final class ChaptersTabViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    weak var readerController: ReaderWindowController?
    var onSelectChapter: ((Int) -> Void)?

    private let searchField = NSSearchField()
    private let sortBtn = NSButton(title: "正序", target: nil, action: nil)
    private let countLabel = NSTextField(labelWithString: "")
    private let tableView = NSTableView()

    private var isReversed = false
    private var filtered: [(index: Int, title: String)] = []

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 370, height: 430))
        view = root

        searchField.placeholderString = "筛选章节标题..."
        searchField.delegate = self
        searchField.controlSize = .small
        searchField.translatesAutoresizingMaskIntoConstraints = false

        sortBtn.bezelStyle = .rounded
        sortBtn.controlSize = .small
        sortBtn.target = self
        sortBtn.action = #selector(toggleSortOrder)
        sortBtn.translatesAutoresizingMaskIntoConstraints = false

        countLabel.font = .systemFont(ofSize: 11)
        countLabel.textColor = .secondaryLabelColor
        countLabel.translatesAutoresizingMaskIntoConstraints = false

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("chapter"))
        col.resizingMask = .autoresizingMask
        tableView.addTableColumn(col)
        tableView.headerView = nil
        tableView.rowHeight = 28
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(handleRowClick)
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        scroll.documentView = tableView

        root.addSubview(searchField)
        root.addSubview(sortBtn)
        root.addSubview(countLabel)
        root.addSubview(scroll)

        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: root.topAnchor, constant: 2),
            searchField.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            searchField.trailingAnchor.constraint(equalTo: sortBtn.leadingAnchor, constant: -8),

            sortBtn.centerYAnchor.constraint(equalTo: searchField.centerYAnchor),
            sortBtn.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            sortBtn.widthAnchor.constraint(equalToConstant: 52),

            countLabel.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 5),
            countLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            countLabel.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),

            scroll.topAnchor.constraint(equalTo: countLabel.bottomAnchor, constant: 5),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 6),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -6),
            scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -8)
        ])
    }

    func reloadChapters(scrollToCurrent: Bool) {
        guard let rc = readerController else { return }
        let query = searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var list = rc.document.chapters.enumerated().compactMap { idx, ch -> (index: Int, title: String)? in
            if query.isEmpty || ch.title.lowercased().contains(query) {
                return (idx, ch.title)
            }
            return nil
        }
        if isReversed {
            list.reverse()
        }
        filtered = list
        countLabel.stringValue = "共 \(rc.document.chapters.count) 章 · 当前第 \(rc.currentChapterIndex + 1) 章"
        tableView.reloadData()

        if scrollToCurrent, let currentRow = filtered.firstIndex(where: { $0.index == rc.currentChapterIndex }) {
            tableView.selectRowIndexes(IndexSet(integer: currentRow), byExtendingSelection: false)
            tableView.scrollRowToVisible(currentRow)
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        reloadChapters(scrollToCurrent: false)
    }

    @objc private func toggleSortOrder() {
        isReversed.toggle()
        sortBtn.title = isReversed ? "倒序" : "正序"
        reloadChapters(scrollToCurrent: true)
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        filtered.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let item = filtered[row]
        let isCurrent = item.index == readerController?.currentChapterIndex

        let cell = NSTableCellView()
        let tf = NSTextField(labelWithString: isCurrent ? "▶ \(item.title)" : item.title)
        tf.lineBreakMode = .byTruncatingTail
        tf.font = .systemFont(ofSize: 12.5, weight: isCurrent ? .semibold : .regular)
        tf.textColor = isCurrent ? .controlAccentColor : .labelColor
        tf.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(tf)

        NSLayoutConstraint.activate([
            tf.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 10),
            tf.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -10),
            tf.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])
        return cell
    }

    @objc private func handleRowClick() {
        let row = tableView.clickedRow
        guard row >= 0 && row < filtered.count else { return }
        onSelectChapter?(filtered[row].index)
    }
}

// MARK: - Tab 3: Full-Text Search

final class FullTextSearchTabViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    weak var readerController: ReaderWindowController?
    var onSelectHit: ((SearchHit) -> Void)?

    private let searchField = NSSearchField()
    private let statusLabel = NSTextField(labelWithString: "输入人名、台词或片段，快速定位到具体章节与行")
    private let tableView = NSTableView()

    private var hits: [SearchHit] = []
    private var searchGeneration: Int = 0
    private var debounceWorkItem: DispatchWorkItem?
    private var lastDocumentPath: String = ""

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 370, height: 430))
        view = root

        searchField.placeholderString = "全文搜索正文关键词（回车或直接输入）..."
        searchField.delegate = self
        searchField.controlSize = .small
        searchField.translatesAutoresizingMaskIntoConstraints = false

        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("hit"))
        col.resizingMask = .autoresizingMask
        tableView.addTableColumn(col)
        tableView.headerView = nil
        tableView.rowHeight = 48
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(handleRowClick)
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        scroll.documentView = tableView

        root.addSubview(searchField)
        root.addSubview(statusLabel)
        root.addSubview(scroll)

        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: root.topAnchor, constant: 2),
            searchField.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            searchField.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),

            statusLabel.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 6),
            statusLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            statusLabel.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),

            scroll.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 6),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -6),
            scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -8)
        ])
    }

    func focusSearchField() {
        handleDocumentUpdated()
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.view.window?.makeFirstResponder(self.searchField)
        }
    }

    func handleDocumentUpdated() {
        let currentPath = readerController?.document.filePath ?? ""
        if currentPath != lastDocumentPath {
            lastDocumentPath = currentPath
            if !searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                scheduleSearch(immediate: true)
            } else {
                hits = []
                statusLabel.stringValue = "当前书籍：\(readerController?.document.title ?? "未打开")"
                tableView.reloadData()
            }
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        scheduleSearch(immediate: false)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            scheduleSearch(immediate: true)
            return true
        }
        return false
    }

    private func scheduleSearch(immediate: Bool) {
        debounceWorkItem?.cancel()
        let query = searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)

        if query.isEmpty {
            searchGeneration += 1
            hits = []
            statusLabel.stringValue = "输入关键词搜索全书正文（点击结果可精准跳转）"
            tableView.reloadData()
            return
        }

        statusLabel.stringValue = "正在搜索「\(query)」..."

        let work = DispatchWorkItem { [weak self] in
            self?.runBackgroundSearch(query: query)
        }
        debounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (immediate ? 0.0 : 0.16), execute: work)
    }

    private func runBackgroundSearch(query: String) {
        guard let doc = readerController?.document else { return }
        searchGeneration += 1
        let gen = searchGeneration
        let cleanBlank = ReaderSettings.shared.cleanBlankLines

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = doc.search(query: query, cleanBlankLines: cleanBlank, maxResults: 300)
            DispatchQueue.main.async {
                guard let self = self, self.searchGeneration == gen else { return }
                self.hits = result.hits
                if result.hits.isEmpty {
                    self.statusLabel.stringValue = "未找到「\(query)」相关内容"
                } else if result.truncated {
                    self.statusLabel.stringValue = "匹配超过 300 处，已展示前 300 处结果"
                } else {
                    self.statusLabel.stringValue = "共找到 \(result.hits.count) 处匹配（点击即定位）"
                }
                self.tableView.reloadData()
            }
        }
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        hits.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let hit = hits[row]
        let cell = NSTableCellView()

        let chapterField = NSTextField(labelWithString: hit.chapterTitle)
        chapterField.font = .systemFont(ofSize: 11, weight: .medium)
        chapterField.textColor = .secondaryLabelColor
        chapterField.lineBreakMode = .byTruncatingTail
        chapterField.translatesAutoresizingMaskIntoConstraints = false

        let attrSnippet = NSMutableAttributedString(
            string: hit.snippet,
            attributes: [
                .font: NSFont.systemFont(ofSize: 12),
                .foregroundColor: NSColor.labelColor
            ]
        )
        if hit.matchRangeInSnippet.location != NSNotFound &&
            hit.matchRangeInSnippet.location + hit.matchRangeInSnippet.length <= attrSnippet.length {
            attrSnippet.addAttributes([
                .foregroundColor: NSColor.controlAccentColor,
                .font: NSFont.systemFont(ofSize: 12, weight: .bold)
            ], range: hit.matchRangeInSnippet)
        }

        let snippetField = NSTextField(labelWithAttributedString: attrSnippet)
        snippetField.lineBreakMode = .byTruncatingTail
        snippetField.translatesAutoresizingMaskIntoConstraints = false

        cell.addSubview(chapterField)
        cell.addSubview(snippetField)

        NSLayoutConstraint.activate([
            chapterField.topAnchor.constraint(equalTo: cell.topAnchor, constant: 6),
            chapterField.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 10),
            chapterField.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -10),

            snippetField.topAnchor.constraint(equalTo: chapterField.bottomAnchor, constant: 3),
            snippetField.leadingAnchor.constraint(equalTo: chapterField.leadingAnchor),
            snippetField.trailingAnchor.constraint(equalTo: chapterField.trailingAnchor)
        ])

        return cell
    }

    @objc private func handleRowClick() {
        let row = tableView.clickedRow
        guard row >= 0 && row < hits.count else { return }
        onSelectHit?(hits[row])
    }
}
