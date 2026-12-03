import Carbon
import Cocoa
import UniformTypeIdentifiers

struct RunningAppInfo {
    let bundleID: String
    let name: String
    let icon: NSImage?
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var readerController: ReaderWindowController!
    private var libraryController: LibraryPanelController!

    private let settingsPopover = NSPopover()
    private let settingsVC = SettingsViewController()

    private var isManuallyHidden = false
    private var lastExternalApp: RunningAppInfo?

    private var selfBundleID: String {
        Bundle.main.bundleIdentifier ?? "local.clearread.app"
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        if let front = NSWorkspace.shared.frontmostApplication,
           let info = makeAppInfo(from: front),
           info.bundleID != selfBundleID {
            lastExternalApp = info
        }

        readerController = ReaderWindowController()
        libraryController = LibraryPanelController(readerController: readerController)

        settingsVC.readerController = readerController
        settingsVC.currentExternalAppProvider = { [weak self] in
            self?.lastExternalApp
        }
        settingsVC.onBindingChanged = { [weak self] in
            self?.evaluateAppBinding(allowShowIfUnbound: true)
        }
        settingsPopover.contentViewController = settingsVC
        settingsPopover.behavior = .transient

        ReaderSettings.shared.onChange = { [weak self] in
            self?.readerController.applyWindowSettings()
            if self?.settingsPopover.isShown == true {
                self?.settingsVC.refreshUI()
            }
        }
        ReaderSettings.shared.onBookshelfChange = { [weak self] in
            self?.libraryController.refreshAll()
        }

        readerController.onRequestSettings = { [weak self] point, view in
            self?.showSettingsPopover(relativeTo: NSRect(x: point.x, y: point.y, width: 1, height: 1), of: view)
        }
        readerController.onRequestLibraryTab = { [weak self] tab in
            self?.openLibrary(tab: tab)
        }
        readerController.onRequestOpenFiles = { [weak self] in
            self?.openFilesDialog()
        }
        readerController.onDocumentStateChanged = { [weak self] in
            self?.settingsVC.refreshUI()
            self?.libraryController.refreshAll()
        }
        readerController.onBossHideRequested = { [weak self] in
            self?.bossHideAll()
        }

        libraryController.onImportFiles = { [weak self] in
            self?.openFilesDialog()
        }
        libraryController.onFilesDropped = { [weak self] urls in
            self?.readerController.importFiles(urls: urls, openFirst: true)
        }

        settingsVC.onImportFiles = { [weak self] in
            self?.settingsPopover.performClose(nil)
            self?.openFilesDialog()
        }
        settingsVC.onOpenLibraryTab = { [weak self] tab in
            self?.settingsPopover.performClose(nil)
            self?.openLibrary(tab: tab)
        }
        settingsVC.onToggleVisibility = { [weak self] in
            self?.settingsPopover.performClose(nil)
            self?.toggleBossVisibility()
        }
        settingsVC.onQuit = {
            NSApp.terminate(nil)
        }

        setupStatusBar()
        setupGlobalHotKeys()
        setupWorkspaceObservers()

        readerController.restoreLastFileIfAvailable()
        evaluateAppBinding(allowShowIfUnbound: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        readerController.saveProgressNow()
        HotKeyManager.shared.unregisterAll()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        let urls = filenames.map { URL(fileURLWithPath: $0) }
        isManuallyHidden = false
        readerController.importFiles(urls: urls, openFirst: true)
        NSApp.reply(toOpenOrPrint: .success)
    }

    // MARK: - App Binding Observers

    private func makeAppInfo(from app: NSRunningApplication) -> RunningAppInfo? {
        let name = app.localizedName ?? ""
        let id = app.bundleIdentifier ?? (name.isEmpty ? "" : "name:\(name)")
        guard !id.isEmpty else { return nil }
        return RunningAppInfo(bundleID: id, name: name.isEmpty ? id : name, icon: app.icon)
    }

    private func setupWorkspaceObservers() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWorkspaceAppActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppResignedActive(_:)),
            name: NSApplication.didResignActiveNotification,
            object: nil
        )
    }

    @objc private func handleWorkspaceAppActivated(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              let info = makeAppInfo(from: app) else {
            return
        }

        if info.bundleID != selfBundleID {
            lastExternalApp = info
        }

        evaluateAppBinding(activatedAppID: info.bundleID, allowShowIfUnbound: false)
    }

    @objc private func handleAppResignedActive(_ notification: Notification) {
        guard let front = NSWorkspace.shared.frontmostApplication,
              let info = makeAppInfo(from: front) else {
            return
        }
        if info.bundleID != selfBundleID {
            lastExternalApp = info
            evaluateAppBinding(activatedAppID: info.bundleID, allowShowIfUnbound: false)
        }
    }

    private func evaluateAppBinding(activatedAppID: String? = nil, allowShowIfUnbound: Bool) {
        guard let boundID = ReaderSettings.shared.boundAppBundleID else {
            // No binding: if not manually hidden and requested (launch / unbind), ensure visible
            if allowShowIfUnbound && !isManuallyHidden {
                readerController.show()
            }
            return
        }

        // Respect explicit Boss Key hide until user explicitly un-hides
        if isManuallyHidden {
            return
        }

        let currentID: String?
        if let activated = activatedAppID {
            currentID = activated
        } else if let front = NSWorkspace.shared.frontmostApplication,
                  let info = makeAppInfo(from: front) {
            currentID = (info.bundleID == selfBundleID) ? lastExternalApp?.bundleID : info.bundleID
        } else {
            currentID = lastExternalApp?.bundleID
        }

        // Keep visible while interacting with ClearRead itself
        if currentID == selfBundleID {
            return
        }

        if currentID == boundID {
            if !readerController.window.isVisible {
                readerController.show()
            }
        } else {
            // Switched away from bound app -> hide immediately
            if settingsPopover.isShown && activatedAppID != nil {
                settingsPopover.performClose(nil)
            }
            if libraryController.panel.isVisible {
                libraryController.hide()
            }
            if readerController.window.isVisible {
                readerController.hide()
            }
        }
    }

    // MARK: - Menu Bar & Hotkeys

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            if let img = NSImage(systemSymbolName: "text.alignleft", accessibilityDescription: "ClearRead") {
                img.isTemplate = true
                button.image = img
            } else {
                button.title = "文"
            }
            button.target = self
            button.action = #selector(handleStatusBarClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "ClearRead · 左键设置 / 右键隐藏切换"
        }
    }

    private func setupGlobalHotKeys() {
        // Cmd + Option + B : Boss key (instant hide / show all windows)
        HotKeyManager.shared.register(
            keyCode: UInt32(kVK_ANSI_B),
            modifiers: UInt32(cmdKey | optionKey)
        ) { [weak self] in
            self?.toggleBossVisibility()
        }

        // Cmd + Option + T : Toggle mouse click-through
        HotKeyManager.shared.register(
            keyCode: UInt32(kVK_ANSI_T),
            modifiers: UInt32(cmdKey | optionKey)
        ) { [weak self] in
            ReaderSettings.shared.clickThrough.toggle()
            self?.settingsVC.refreshUI()
        }
    }

    private func bossHideAll() {
        isManuallyHidden = true
        settingsPopover.performClose(nil)
        libraryController.hide()
        readerController.hide()
    }

    private func toggleBossVisibility() {
        if readerController.window.isVisible || libraryController.panel.isVisible {
            bossHideAll()
        } else {
            isManuallyHidden = false
            readerController.show()
        }
    }

    private func openLibrary(tab: LibraryTab) {
        libraryController.show(tab: tab, relativeTo: readerController.window)
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            toggleMenuBarPopover(sender)
            return
        }
        if event.type == .rightMouseUp {
            toggleBossVisibility()
        } else {
            toggleMenuBarPopover(sender)
        }
    }

    private func toggleMenuBarPopover(_ button: NSStatusBarButton) {
        if settingsPopover.isShown {
            settingsPopover.performClose(nil)
        } else {
            showSettingsPopover(relativeTo: button.bounds, of: button)
        }
    }

    private func showSettingsPopover(relativeTo rect: NSRect, of view: NSView) {
        // Capture current frontmost external app before activating ClearRead
        if let front = NSWorkspace.shared.frontmostApplication,
           let info = makeAppInfo(from: front),
           info.bundleID != selfBundleID {
            lastExternalApp = info
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsVC.refreshUI()
        settingsPopover.show(relativeTo: rect, of: view, preferredEdge: .minY)
    }

    private func openFilesDialog() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.title = "导入本地小说（支持多选 .txt）"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.plainText]

        if panel.runModal() == .OK, !panel.urls.isEmpty {
            isManuallyHidden = false
            readerController.importFiles(urls: panel.urls, openFirst: true)
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
