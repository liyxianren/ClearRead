import Cocoa

struct ResizeEdge: OptionSet {
    let rawValue: Int
    static let left   = ResizeEdge(rawValue: 1 << 0)
    static let right  = ResizeEdge(rawValue: 1 << 1)
    static let top    = ResizeEdge(rawValue: 1 << 2)
    static let bottom = ResizeEdge(rawValue: 1 << 3)
}

final class TransparentReaderWindow: NSWindow {
    var onKeyAction: ((NSEvent) -> Bool)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        if onKeyAction?(event) == true {
            return
        }
        super.keyDown(with: event)
    }
}

final class ReaderContainerView: NSView {
    var isActivelyAdjusting = false {
        didSet { needsDisplay = true }
    }
    var isDropHighlighted = false {
        didSet { needsDisplay = true }
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let settings = ReaderSettings.shared

        if settings.backgroundOpacity > 0.001 {
            let path = NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8)
            settings.resolvedBackgroundColor.setFill()
            path.fill()
        } else if !settings.clickThrough {
            NSColor(white: 0.5, alpha: 0.005).setFill()
            bounds.fill()
        }

        if isDropHighlighted {
            let insetRect = bounds.insetBy(dx: 1.5, dy: 1.5)
            let path = NSBezierPath(roundedRect: insetRect, xRadius: 6, yRadius: 6)
            path.lineWidth = 2.0
            NSColor.controlAccentColor.withAlphaComponent(0.75).setStroke()
            path.stroke()
        } else if isActivelyAdjusting || settings.showGuideBorder {
            let insetRect = bounds.insetBy(dx: 1.0, dy: 1.0)
            let path = NSBezierPath(roundedRect: insetRect, xRadius: 6, yRadius: 6)
            path.lineWidth = 1.0
            let pattern: [CGFloat] = [4.0, 3.0]
            path.setLineDash(pattern, count: 2, phase: 0)
            NSColor.labelColor.withAlphaComponent(isActivelyAdjusting ? 0.35 : 0.22).setStroke()
            path.stroke()

            let handleSize: CGFloat = 6
            let cornerColor = NSColor.labelColor.withAlphaComponent(isActivelyAdjusting ? 0.45 : 0.25)
            cornerColor.setFill()
            let corners = [
                NSRect(x: 2, y: 2, width: handleSize, height: 1.5),
                NSRect(x: 2, y: 2, width: 1.5, height: handleSize),
                NSRect(x: bounds.maxX - handleSize - 2, y: 2, width: handleSize, height: 1.5),
                NSRect(x: bounds.maxX - 3.5, y: 2, width: 1.5, height: handleSize),
                NSRect(x: 2, y: bounds.maxY - 3.5, width: handleSize, height: 1.5),
                NSRect(x: 2, y: bounds.maxY - handleSize - 2, width: 1.5, height: handleSize),
                NSRect(x: bounds.maxX - handleSize - 2, y: bounds.maxY - 3.5, width: handleSize, height: 1.5),
                NSRect(x: bounds.maxX - 3.5, y: bounds.maxY - handleSize - 2, width: 1.5, height: handleSize)
            ]
            for rect in corners {
                rect.fill()
            }
        }
    }
}

final class InteractionOverlayView: NSView {
    weak var scrollView: NSScrollView?
    weak var containerView: ReaderContainerView?

    var onRightClick: ((NSPoint, NSView) -> Void)?
    var onFilesDropped: (([URL]) -> Void)?
    var onWindowFrameChanged: ((NSRect) -> Void)?
    var onScrollActivity: (() -> Void)?
    var onOverscrollNextChapter: (() -> Void)?
    var onOverscrollPrevChapter: (() -> Void)?
    var onHoverChanged: ((Bool) -> Void)?

    private(set) var isMouseInside = false

    private let resizeMargin: CGFloat = 14.0
    private let cornerMargin: CGFloat = 18.0
    private let minWidth: CGFloat = 140.0
    private let minHeight: CGFloat = 36.0

    private var activeEdges: ResizeEdge = []
    private var isDraggingWindow = false
    private var dragStartMouse: NSPoint = .zero
    private var dragStartFrame: NSRect = .zero
    private var trackingArea: NSTrackingArea?
    private var fontWheelAccumulator: CGFloat = 0

    private var lastBottomReachTime: TimeInterval?
    private var lastTopReachTime: TimeInterval?
    private var lastChapterSwitchTime: TimeInterval = 0

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isOpaque: Bool { false }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    private func detectEdges(at point: NSPoint) -> ResizeEdge {
        var edges: ResizeEdge = []
        let nearLeft = point.x <= cornerMargin
        let nearRight = point.x >= bounds.width - cornerMargin
        let nearBottom = point.y <= cornerMargin
        let nearTop = point.y >= bounds.height - cornerMargin

        if (nearLeft || nearRight) && (nearTop || nearBottom) {
            if nearLeft { edges.insert(.left) }
            if nearRight { edges.insert(.right) }
            if nearBottom { edges.insert(.bottom) }
            if nearTop { edges.insert(.top) }
            return edges
        }

        if point.x <= resizeMargin { edges.insert(.left) }
        if point.x >= bounds.width - resizeMargin { edges.insert(.right) }
        if point.y <= resizeMargin { edges.insert(.bottom) }
        if point.y >= bounds.height - resizeMargin { edges.insert(.top) }
        return edges
    }

    private func cursor(for edges: ResizeEdge) -> NSCursor {
        if edges.isEmpty {
            return .arrow
        }
        let horizontal = edges.contains(.left) || edges.contains(.right)
        let vertical = edges.contains(.top) || edges.contains(.bottom)
        if horizontal && vertical {
            return .crosshair
        } else if horizontal {
            return .resizeLeftRight
        } else {
            return .resizeUpDown
        }
    }

    override func mouseEntered(with event: NSEvent) {
        isMouseInside = true
        onHoverChanged?(true)
    }

    override func mouseMoved(with event: NSEvent) {
        if !isMouseInside {
            isMouseInside = true
            onHoverChanged?(true)
        }
        let pt = convert(event.locationInWindow, from: nil)
        let edges = detectEdges(at: pt)
        cursor(for: edges).set()
    }

    override func mouseExited(with event: NSEvent) {
        isMouseInside = false
        if !isDraggingWindow && activeEdges.isEmpty {
            NSCursor.arrow.set()
            onHoverChanged?(false)
        }
    }

    override func mouseDown(with event: NSEvent) {
        guard let window = window else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)

        let pt = convert(event.locationInWindow, from: nil)
        activeEdges = detectEdges(at: pt)
        dragStartMouse = NSEvent.mouseLocation
        dragStartFrame = window.frame
        isDraggingWindow = activeEdges.isEmpty

        containerView?.isActivelyAdjusting = true
        if isDraggingWindow {
            NSCursor.closedHand.set()
        } else {
            cursor(for: activeEdges).set()
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window = window else { return }
        let currentMouse = NSEvent.mouseLocation
        let dx = currentMouse.x - dragStartMouse.x
        let dy = currentMouse.y - dragStartMouse.y

        if isDraggingWindow {
            var newOrigin = dragStartFrame.origin
            newOrigin.x += dx
            newOrigin.y += dy
            window.setFrameOrigin(newOrigin)
            return
        }

        if !activeEdges.isEmpty {
            var newFrame = dragStartFrame

            if activeEdges.contains(.right) {
                newFrame.size.width = max(minWidth, dragStartFrame.width + dx)
            }
            if activeEdges.contains(.left) {
                let proposedWidth = max(minWidth, dragStartFrame.width - dx)
                let actualDelta = dragStartFrame.width - proposedWidth
                newFrame.origin.x = dragStartFrame.origin.x + actualDelta
                newFrame.size.width = proposedWidth
            }
            if activeEdges.contains(.top) {
                newFrame.size.height = max(minHeight, dragStartFrame.height + dy)
            }
            if activeEdges.contains(.bottom) {
                let proposedHeight = max(minHeight, dragStartFrame.height - dy)
                let actualDelta = dragStartFrame.height - proposedHeight
                newFrame.origin.y = dragStartFrame.origin.y + actualDelta
                newFrame.size.height = proposedHeight
            }

            window.setFrame(newFrame, display: true)
            onWindowFrameChanged?(newFrame)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if let window = window, (isDraggingWindow || !activeEdges.isEmpty) {
            onWindowFrameChanged?(window.frame)
        }
        isDraggingWindow = false
        activeEdges = []
        containerView?.isActivelyAdjusting = false

        let pt = convert(event.locationInWindow, from: nil)
        cursor(for: detectEdges(at: pt)).set()
        if !isMouseInside {
            onHoverChanged?(false)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        onRightClick?(pt, self)
    }

    override func scrollWheel(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        // Option + Scroll: smoothly adjust text opacity
        if flags.contains(.option) {
            guard event.momentumPhase == [] else { return }
            let delta = Double(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.003 : 0.025)
            if abs(delta) > 0.0001 {
                ReaderSettings.shared.textOpacity += delta
            }
            return
        }

        // Command + Scroll: adjust font size cleanly in 1pt steps
        if flags.contains(.command) {
            guard event.momentumPhase == [] else { return }
            let step = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 6.0
            fontWheelAccumulator += step
            let threshold: CGFloat = 10.0
            if fontWheelAccumulator >= threshold {
                fontWheelAccumulator = 0
                ReaderSettings.shared.fontSize += 1
            } else if fontWheelAccumulator <= -threshold {
                fontWheelAccumulator = 0
                ReaderSettings.shared.fontSize -= 1
            }
            return
        }

        guard let scrollView = scrollView else { return }
        scrollView.scrollWheel(with: event)
        onScrollActivity?()

        guard event.momentumPhase == [] else { return }
        let now = Date.timeIntervalSinceReferenceDate
        guard now - lastChapterSwitchTime > 0.7 else { return }

        guard let docView = scrollView.documentView else { return }
        let visible = scrollView.contentView.documentVisibleRect
        let maxY = max(0, docView.bounds.height - visible.height)

        let atBottom = visible.origin.y >= maxY - 2
        let atTop = visible.origin.y <= 2

        if atBottom && event.scrollingDeltaY < -3 {
            if let firstHit = lastBottomReachTime {
                if now - firstHit > 0.35 {
                    lastBottomReachTime = nil
                    lastChapterSwitchTime = now
                    onOverscrollNextChapter?()
                }
            } else {
                lastBottomReachTime = now
            }
        } else if !atBottom {
            lastBottomReachTime = nil
        }

        if atTop && event.scrollingDeltaY > 3 {
            if let firstHit = lastTopReachTime {
                if now - firstHit > 0.35 {
                    lastTopReachTime = nil
                    lastChapterSwitchTime = now
                    onOverscrollPrevChapter?()
                }
            } else {
                lastTopReachTime = now
            }
        } else if !atTop {
            lastTopReachTime = nil
        }
    }

    // MARK: - Drag and Drop .txt files

    private func droppedTextURLs(from sender: NSDraggingInfo) -> [URL] {
        guard let urls = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] else {
            return []
        }
        return urls.filter { url in
            let ext = url.pathExtension.lowercased()
            return ext == "txt" || ext == "md" || ext == "text" || ext == "log" || ext.isEmpty
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if !droppedTextURLs(from: sender).isEmpty {
            containerView?.isDropHighlighted = true
            return .copy
        }
        return []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        containerView?.isDropHighlighted = false
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        containerView?.isDropHighlighted = false
        let urls = droppedTextURLs(from: sender)
        if !urls.isEmpty {
            onFilesDropped?(urls)
            return true
        }
        return false
    }
}

final class ReaderWindowController {
    let window: TransparentReaderWindow
    let containerView: ReaderContainerView
    let scrollView: NSScrollView
    let textView: NSTextView
    let overlayView: InteractionOverlayView

    private(set) var document: NovelDocument = NovelDocument.welcomeSample()
    private(set) var currentChapterIndex: Int = 0

    var onRequestSettings: ((NSPoint, NSView) -> Void)?
    var onRequestLibraryTab: ((LibraryTab) -> Void)?
    var onRequestOpenFiles: (() -> Void)?
    var onDocumentStateChanged: (() -> Void)?
    var onBossHideRequested: (() -> Void)?

    private var saveWorkItem: DispatchWorkItem?
    private var highlightClearWorkItem: DispatchWorkItem?
    private var revealWorkItem: DispatchWorkItem?
    private var borderPreviewWorkItem: DispatchWorkItem?
    private var isTemporarilyRevealed = false

    private var lastAppliedFontSize: Double = ReaderSettings.shared.fontSize
    private var lastAppliedLineSpacing: Double = ReaderSettings.shared.lineSpacing
    private var lastAppliedParagraphSpacing: Double = ReaderSettings.shared.paragraphSpacing
    private var lastAppliedFontName: String = ReaderSettings.shared.fontName
    private var lastAppliedCleanBlankLines: Bool = ReaderSettings.shared.cleanBlankLines

    init() {
        let defaultRect: NSRect
        if let saved = ReaderSettings.shared.savedWindowFrame {
            defaultRect = saved
        } else if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            let w: CGFloat = 460
            let h: CGFloat = 240
            let x = visible.midX - w / 2
            let y = visible.minY + 120
            defaultRect = NSRect(x: x, y: y, width: w, height: h)
        } else {
            defaultRect = NSRect(x: 300, y: 200, width: 460, height: 240)
        }

        window = TransparentReaderWindow(
            contentRect: defaultRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.isMovableByWindowBackground = false
        window.isReleasedWhenClosed = false

        containerView = ReaderContainerView(frame: NSRect(origin: .zero, size: defaultRect.size))
        containerView.autoresizingMask = [.width, .height]

        scrollView = NSScrollView(frame: containerView.bounds)
        scrollView.autoresizingMask = [.width, .height]
        scrollView.drawsBackground = false
        scrollView.contentView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        scrollView.scrollerStyle = .overlay

        let textStorage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        textStorage.addLayoutManager(layoutManager)
        let textContainer = NSTextContainer(size: NSSize(width: defaultRect.width, height: .greatestFiniteMagnitude))
        textContainer.widthTracksTextView = true
        layoutManager.addTextContainer(textContainer)

        textView = NSTextView(frame: NSRect(origin: .zero, size: defaultRect.size), textContainer: textContainer)
        textView.drawsBackground = false
        textView.isEditable = false
        textView.isSelectable = false
        textView.isRichText = false
        textView.usesAdaptiveColorMappingForDarkAppearance = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)

        scrollView.documentView = textView

        overlayView = InteractionOverlayView(frame: containerView.bounds)
        overlayView.autoresizingMask = [.width, .height]
        overlayView.scrollView = scrollView
        overlayView.containerView = containerView

        containerView.addSubview(scrollView)
        containerView.addSubview(overlayView)
        window.contentView = containerView

        wireCallbacks()
        applyWindowSettings()
        renderCurrentChapter(scrollFraction: 0)
    }

    private func wireCallbacks() {
        overlayView.onRightClick = { [weak self] pt, view in
            self?.onRequestSettings?(pt, view)
        }
        overlayView.onFilesDropped = { [weak self] urls in
            self?.importFiles(urls: urls, openFirst: true)
        }
        overlayView.onWindowFrameChanged = { [weak self] frame in
            ReaderSettings.shared.savedWindowFrame = frame
            self?.updateDynamicInset()
        }
        overlayView.onScrollActivity = { [weak self] in
            self?.scheduleSaveProgress()
        }
        overlayView.onOverscrollNextChapter = { [weak self] in
            self?.nextChapter()
        }
        overlayView.onOverscrollPrevChapter = { [weak self] in
            self?.previousChapter(scrollToBottom: true)
        }
        overlayView.onHoverChanged = { [weak self] _ in
            self?.updateAutoHideOpacity(animated: true)
        }

        window.onKeyAction = { [weak self] event in
            self?.handleKeyEvent(event) ?? false
        }
    }

    func show() {
        applyWindowSettings()
        updateDynamicInset()
        window.orderFrontRegardless()
        updateAutoHideOpacity(animated: false)
    }

    func setBoxSize(width: CGFloat? = nil, height: CGFloat? = nil, showTemporaryBorder: Bool = true) {
        let current = window.frame
        let newW = max(140, min(1400, width ?? current.width))
        let newH = max(36, min(900, height ?? current.height))

        // Keep top-left corner anchored so expanding/shrinking feels natural
        let topY = current.maxY
        var newFrame = NSRect(x: current.minX, y: topY - newH, width: newW, height: newH)

        if let screen = window.screen ?? NSScreen.main {
            let visible = screen.visibleFrame
            if newFrame.maxX > visible.maxX {
                newFrame.origin.x = max(visible.minX, visible.maxX - newFrame.width)
            }
            if newFrame.minY < visible.minY {
                newFrame.origin.y = visible.minY
            }
        }

        let frac = currentScrollFraction()
        window.setFrame(newFrame, display: true)
        updateDynamicInset()
        if let lm = textView.layoutManager, let tc = textView.textContainer {
            lm.ensureLayout(for: tc)
        }
        scroll(toFraction: frac)
        ReaderSettings.shared.savedWindowFrame = window.frame

        if showTemporaryBorder {
            flashGuideBorder()
        }
    }

    private func updateDynamicInset() {
        let h = window.frame.height
        let vInset: CGFloat = h < 64 ? 3 : (h < 100 ? 5 : 6)
        let hInset: CGFloat = window.frame.width < 220 ? 4 : 6
        if textView.textContainerInset.height != vInset || textView.textContainerInset.width != hInset {
            textView.textContainerInset = NSSize(width: hInset, height: vInset)
        }
    }

    private func flashGuideBorder() {
        containerView.isActivelyAdjusting = true
        borderPreviewWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.containerView.isActivelyAdjusting = false
        }
        borderPreviewWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: item)
    }

    func hide() {
        saveProgressNow()
        window.orderOut(nil)
    }

    func toggleVisibility() {
        if window.isVisible {
            hide()
        } else {
            show()
        }
    }

    func temporarilyReveal(seconds: TimeInterval = 2.4) {
        isTemporarilyRevealed = true
        updateAutoHideOpacity(animated: true)
        revealWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.isTemporarilyRevealed = false
            self?.updateAutoHideOpacity(animated: true)
        }
        revealWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    private func updateAutoHideOpacity(animated: Bool) {
        let settings = ReaderSettings.shared
        let shouldHideText = settings.autoHideOnMouseExit
            && !settings.clickThrough
            && !overlayView.isMouseInside
            && !containerView.isActivelyAdjusting
            && !isTemporarilyRevealed

        let targetAlpha: CGFloat = shouldHideText ? 0.0 : 1.0
        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.14
                scrollView.animator().alphaValue = targetAlpha
            }
        } else {
            scrollView.alphaValue = targetAlpha
        }
    }

    func applyWindowSettings() {
        let settings = ReaderSettings.shared
        window.level = settings.alwaysOnTop ? .floating : .normal
        window.ignoresMouseEvents = settings.clickThrough

        if settings.joinAllSpaces {
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        } else {
            window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        }

        containerView.needsDisplay = true
        updateAutoHideOpacity(animated: false)

        if lastAppliedCleanBlankLines != settings.cleanBlankLines {
            lastAppliedCleanBlankLines = settings.cleanBlankLines
            renderCurrentChapter(scrollFraction: currentScrollFraction())
        } else {
            updateTextAppearance()
        }
    }

    private func updateTextAppearance() {
        let settings = ReaderSettings.shared
        guard let storage = textView.textStorage, storage.length > 0 else { return }

        let layoutChanged = (
            abs(lastAppliedFontSize - settings.fontSize) > 0.01 ||
            abs(lastAppliedLineSpacing - settings.lineSpacing) > 0.01 ||
            abs(lastAppliedParagraphSpacing - settings.paragraphSpacing) > 0.01 ||
            lastAppliedFontName != settings.fontName
        )

        let previousFraction = currentScrollFraction()

        let fullRange = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.addAttribute(.foregroundColor, value: settings.resolvedTextColor, range: fullRange)

        if layoutChanged {
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.lineHeightMultiple = CGFloat(settings.lineSpacing)
            paragraphStyle.paragraphSpacing = CGFloat(settings.paragraphSpacing)
            storage.addAttribute(.font, value: settings.resolvedFont, range: fullRange)
            storage.addAttribute(.paragraphStyle, value: paragraphStyle, range: fullRange)

            lastAppliedFontSize = settings.fontSize
            lastAppliedLineSpacing = settings.lineSpacing
            lastAppliedParagraphSpacing = settings.paragraphSpacing
            lastAppliedFontName = settings.fontName
        }
        storage.endEditing()

        if layoutChanged {
            if let lm = textView.layoutManager, let tc = textView.textContainer {
                lm.ensureLayout(for: tc)
            }
            scroll(toFraction: previousFraction)
        }
    }

    func importFiles(urls: [URL], openFirst: Bool = true) {
        guard !urls.isEmpty else { return }
        var firstLoadedURL: URL?

        for url in urls {
            do {
                let doc = try NovelDocument.load(from: url)
                let saved = ReaderSettings.shared.progress(for: doc.filePath)
                let chIdx = min(max(0, saved?.chapterIndex ?? 0), max(0, doc.chapters.count - 1))
                let frac = saved?.scrollFraction ?? 0
                let chTitle = doc.chapters.indices.contains(chIdx) ? doc.chapters[chIdx].title : doc.title

                ReaderSettings.shared.upsertBookshelf(
                    filePath: doc.filePath,
                    title: doc.title,
                    chapterCount: doc.chapters.count,
                    chapterIndex: chIdx,
                    chapterTitle: chTitle,
                    scrollFraction: frac,
                    touchReadDate: url == urls.first
                )

                if firstLoadedURL == nil {
                    firstLoadedURL = url
                }
            } catch {
                // If only one file was imported and it failed, notify user
                if urls.count == 1 {
                    let alert = NSAlert()
                    alert.messageText = "无法导入文件"
                    alert.informativeText = error.localizedDescription
                    alert.alertStyle = .warning
                    alert.runModal()
                }
            }
        }

        if openFirst, let target = firstLoadedURL {
            openFile(url: target)
        } else {
            onDocumentStateChanged?()
        }
    }

    func openFile(url: URL) {
        do {
            let doc = try NovelDocument.load(from: url)
            saveProgressNow()
            document = doc
            ReaderSettings.shared.lastFilePath = doc.filePath

            let saved = ReaderSettings.shared.progress(for: doc.filePath)
            let targetChapter = min(max(0, saved?.chapterIndex ?? 0), max(0, doc.chapters.count - 1))
            let targetFraction = saved?.scrollFraction ?? 0

            currentChapterIndex = targetChapter
            renderCurrentChapter(scrollFraction: targetFraction)

            ReaderSettings.shared.upsertBookshelf(
                filePath: doc.filePath,
                title: doc.title,
                chapterCount: doc.chapters.count,
                chapterIndex: currentChapterIndex,
                chapterTitle: currentChapterTitle,
                scrollFraction: targetFraction,
                touchReadDate: true
            )

            if !window.isVisible {
                show()
            } else {
                temporarilyReveal()
            }
            onDocumentStateChanged?()
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法打开文件"
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .warning
            alert.runModal()
        }
    }

    func restoreLastFileIfAvailable() {
        guard let path = ReaderSettings.shared.lastFilePath,
              !path.isEmpty,
              FileManager.default.fileExists(atPath: path) else {
            return
        }
        openFile(url: URL(fileURLWithPath: path))
    }

    func jumpToChapter(_ index: Int, scrollFraction: Double = 0, highlightUTF16Range: NSRange? = nil) {
        guard index >= 0 && index < document.chapters.count else { return }
        saveProgressNow()

        let sameChapter = (index == currentChapterIndex)
        currentChapterIndex = index

        if !sameChapter || highlightUTF16Range == nil {
            renderCurrentChapter(scrollFraction: scrollFraction, highlightUTF16Range: highlightUTF16Range)
        } else if let range = highlightUTF16Range {
            scrollToAndFlash(utf16Range: range)
        }

        if !window.isVisible {
            show()
        } else {
            temporarilyReveal()
        }

        saveProgressNow()
        onDocumentStateChanged?()
    }

    func nextChapter() {
        guard currentChapterIndex + 1 < document.chapters.count else { return }
        jumpToChapter(currentChapterIndex + 1, scrollFraction: 0)
    }

    func previousChapter(scrollToBottom: Bool = false) {
        guard currentChapterIndex > 0 else { return }
        jumpToChapter(currentChapterIndex - 1, scrollFraction: scrollToBottom ? 1.0 : 0.0)
    }

    var currentChapterTitle: String {
        guard currentChapterIndex >= 0 && currentChapterIndex < document.chapters.count else { return "" }
        return document.chapters[currentChapterIndex].title
    }

    var overallProgressPercent: Double {
        document.overallProgressPercent(chapterIndex: currentChapterIndex, scrollFraction: currentScrollFraction())
    }

    private func renderCurrentChapter(scrollFraction: Double, highlightUTF16Range: NSRange? = nil) {
        guard currentChapterIndex >= 0 && currentChapterIndex < document.chapters.count else { return }
        let settings = ReaderSettings.shared
        let displayString = document.displayContent(
            for: currentChapterIndex,
            cleanBlankLines: settings.cleanBlankLines
        )

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineHeightMultiple = CGFloat(settings.lineSpacing)
        paragraphStyle.paragraphSpacing = CGFloat(settings.paragraphSpacing)

        let attrs: [NSAttributedString.Key: Any] = [
            .font: settings.resolvedFont,
            .foregroundColor: settings.resolvedTextColor,
            .paragraphStyle: paragraphStyle
        ]

        highlightClearWorkItem?.cancel()
        let attrStr = NSAttributedString(string: displayString, attributes: attrs)
        textView.textStorage?.setAttributedString(attrStr)

        lastAppliedFontSize = settings.fontSize
        lastAppliedLineSpacing = settings.lineSpacing
        lastAppliedParagraphSpacing = settings.paragraphSpacing
        lastAppliedFontName = settings.fontName
        lastAppliedCleanBlankLines = settings.cleanBlankLines

        if let lm = textView.layoutManager, let tc = textView.textContainer {
            lm.ensureLayout(for: tc)
        }

        DispatchQueue.main.async { [weak self] in
            if let range = highlightUTF16Range {
                self?.scrollToAndFlash(utf16Range: range)
            } else {
                self?.scroll(toFraction: scrollFraction)
            }
        }
    }

    private func scrollToAndFlash(utf16Range: NSRange) {
        guard let storage = textView.textStorage,
              let lm = textView.layoutManager,
              let tc = textView.textContainer,
              utf16Range.location != NSNotFound,
              utf16Range.location + utf16Range.length <= storage.length else {
            return
        }

        lm.ensureLayout(for: tc)
        let glyphRange = lm.glyphRange(forCharacterRange: utf16Range, actualCharacterRange: nil)
        let rect = lm.boundingRect(forGlyphRange: glyphRange, in: tc)
        let insetY = textView.textContainerInset.height

        let visibleHeight = scrollView.contentView.bounds.height
        let docHeight = scrollView.documentView?.bounds.height ?? 0
        let maxY = max(0, docHeight - visibleHeight)
        let targetY = min(max(rect.origin.y + insetY - visibleHeight * 0.28, 0), maxY)

        scrollView.contentView.scroll(to: NSPoint(x: 0, y: targetY))
        scrollView.reflectScrolledClipView(scrollView.contentView)

        // Subtle temporary accent highlight on the matched keyword
        highlightClearWorkItem?.cancel()
        let fullRange = NSRange(location: 0, length: storage.length)
        let normalColor = ReaderSettings.shared.resolvedTextColor
        let highlightAlpha = min(max(ReaderSettings.shared.textOpacity + 0.35, 0.75), 1.0)
        let highlightColor = NSColor.controlAccentColor.withAlphaComponent(CGFloat(highlightAlpha))

        storage.beginEditing()
        storage.addAttribute(.foregroundColor, value: normalColor, range: fullRange)
        storage.removeAttribute(.backgroundColor, range: fullRange)
        storage.addAttribute(.foregroundColor, value: highlightColor, range: utf16Range)
        storage.addAttribute(
            .backgroundColor,
            value: NSColor.controlAccentColor.withAlphaComponent(0.16),
            range: utf16Range
        )
        storage.endEditing()

        let clearItem = DispatchWorkItem { [weak self] in
            guard let self = self, let st = self.textView.textStorage, st.length > 0 else { return }
            let range = NSRange(location: 0, length: st.length)
            st.beginEditing()
            st.addAttribute(.foregroundColor, value: ReaderSettings.shared.resolvedTextColor, range: range)
            st.removeAttribute(.backgroundColor, range: range)
            st.endEditing()
        }
        highlightClearWorkItem = clearItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: clearItem)
        scheduleSaveProgress()
    }

    func currentScrollFraction() -> Double {
        guard let docView = scrollView.documentView else { return 0 }
        let visible = scrollView.contentView.documentVisibleRect
        let maxY = docView.bounds.height - visible.height
        guard maxY > 1 else { return 0 }
        return min(max(Double(visible.origin.y / maxY), 0), 1)
    }

    private func scroll(toFraction fraction: Double) {
        guard let docView = scrollView.documentView else { return }
        let clamped = min(max(fraction, 0), 1)
        let visibleHeight = scrollView.contentView.bounds.height
        let maxY = max(0, docView.bounds.height - visibleHeight)
        let targetY = CGFloat(clamped) * maxY
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: targetY))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    private func scrollBy(deltaY: CGFloat) {
        guard let docView = scrollView.documentView else { return }
        let visible = scrollView.contentView.documentVisibleRect
        let maxY = max(0, docView.bounds.height - visible.height)
        let targetY = min(max(visible.origin.y + deltaY, 0), maxY)
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: targetY))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        scheduleSaveProgress()
    }

    private func scheduleSaveProgress() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveProgressNow()
        }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: item)
    }

    func saveProgressNow() {
        guard !document.filePath.isEmpty else { return }
        let frac = currentScrollFraction()
        let progress = BookProgress(
            chapterIndex: currentChapterIndex,
            scrollFraction: frac
        )
        ReaderSettings.shared.saveProgress(progress, for: document.filePath)
        ReaderSettings.shared.upsertBookshelf(
            filePath: document.filePath,
            title: document.title,
            chapterCount: document.chapters.count,
            chapterIndex: currentChapterIndex,
            chapterTitle: currentChapterTitle,
            scrollFraction: frac,
            touchReadDate: false
        )
    }

    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let pageStep = max(60, scrollView.contentView.bounds.height * 0.85)
        let lineStep = CGFloat(ReaderSettings.shared.fontSize * ReaderSettings.shared.lineSpacing * 2.0)

        if flags.contains(.command) {
            switch event.charactersIgnoringModifiers {
            case "=", "+":
                ReaderSettings.shared.fontSize += 1
                return true
            case "-":
                ReaderSettings.shared.fontSize -= 1
                return true
            case "o", "O":
                onRequestOpenFiles?()
                return true
            case "b", "B":
                onRequestLibraryTab?(.bookshelf)
                return true
            case "l", "L":
                onRequestLibraryTab?(.chapters)
                return true
            case "f", "F":
                onRequestLibraryTab?(.search)
                return true
            case ",":
                onRequestSettings?(NSPoint(x: overlayView.bounds.midX, y: overlayView.bounds.midY), overlayView)
                return true
            default:
                break
            }

            if event.keyCode == 126 {
                ReaderSettings.shared.textOpacity += 0.05
                return true
            }
            if event.keyCode == 125 {
                ReaderSettings.shared.textOpacity -= 0.05
                return true
            }
            return false
        }

        switch event.keyCode {
        case 53: // Esc -> instant boss hide
            onBossHideRequested?()
            return true
        case 49: // Space / Shift+Space
            scrollBy(deltaY: flags.contains(.shift) ? -pageStep : pageStep)
            return true
        case 121: // Page Down
            scrollBy(deltaY: pageStep)
            return true
        case 116: // Page Up
            scrollBy(deltaY: -pageStep)
            return true
        case 125: // Down Arrow
            scrollBy(deltaY: lineStep)
            return true
        case 126: // Up Arrow
            scrollBy(deltaY: -lineStep)
            return true
        case 124: // Right Arrow -> Next chapter
            nextChapter()
            return true
        case 123: // Left Arrow -> Prev chapter
            previousChapter()
            return true
        default:
            break
        }

        if let chars = event.charactersIgnoringModifiers {
            switch chars {
            case "j":
                scrollBy(deltaY: lineStep)
                return true
            case "k":
                scrollBy(deltaY: -lineStep)
                return true
            case "]":
                nextChapter()
                return true
            case "[":
                previousChapter()
                return true
            default:
                break
            }
        }

        return false
    }
}
