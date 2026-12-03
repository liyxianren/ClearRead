import Cocoa

final class SettingsViewController: NSViewController {
    weak var readerController: ReaderWindowController?

    var onImportFiles: (() -> Void)?
    var onOpenLibraryTab: ((LibraryTab) -> Void)?
    var onToggleVisibility: (() -> Void)?
    var onQuit: (() -> Void)?
    var onBindingChanged: (() -> Void)?
    var currentExternalAppProvider: (() -> RunningAppInfo?)?

    private let bookTitleLabel = NSTextField(labelWithString: "")
    private let chapterLabel = NSTextField(labelWithString: "")

    private let textOpacitySlider = NSSlider(value: 0.55, minValue: 0.02, maxValue: 1.0, target: nil, action: nil)
    private let textOpacityValue = NSTextField(labelWithString: "")

    private let fontSizeSlider = NSSlider(value: 16, minValue: 10, maxValue: 48, target: nil, action: nil)
    private let fontSizeValue = NSTextField(labelWithString: "")

    private let lineSpacingSlider = NSSlider(value: 1.15, minValue: 0.55, maxValue: 4.0, target: nil, action: nil)
    private let lineSpacingValue = NSTextField(labelWithString: "")

    private let paragraphSpacingSlider = NSSlider(value: 2.0, minValue: 0.0, maxValue: 40.0, target: nil, action: nil)
    private let paragraphSpacingValue = NSTextField(labelWithString: "")

    private let boxWidthSlider = NSSlider(value: 460, minValue: 140, maxValue: 1200, target: nil, action: nil)
    private let boxWidthValue = NSTextField(labelWithString: "")

    private let boxHeightSlider = NSSlider(value: 240, minValue: 36, maxValue: 800, target: nil, action: nil)
    private let boxHeightValue = NSTextField(labelWithString: "")

    private let bgOpacitySlider = NSSlider(value: 0.0, minValue: 0.0, maxValue: 0.9, target: nil, action: nil)
    private let bgOpacityValue = NSTextField(labelWithString: "")

    private let fontPopup = NSPopUpButton()
    private let colorWell = NSColorWell()
    private var swatchButtons: [NSButton] = []

    private let boundAppPopup = NSPopUpButton()
    private let bindCurrentBtn = NSButton(title: "绑定当前", target: nil, action: nil)
    private let boundStatusLabel = NSTextField(labelWithString: "")

    private let alwaysOnTopCheck = NSButton(checkboxWithTitle: "窗口置顶", target: nil, action: nil)
    private let allSpacesCheck = NSButton(checkboxWithTitle: "跨桌面跟随", target: nil, action: nil)
    private let guideBorderCheck = NSButton(checkboxWithTitle: "常显虚线框", target: nil, action: nil)
    private let clickThroughCheck = NSButton(checkboxWithTitle: "鼠标穿透 (⌘⌥T)", target: nil, action: nil)
    private let autoHideCheck = NSButton(checkboxWithTitle: "移出自动隐藏", target: nil, action: nil)
    private let cleanBlankCheck = NSButton(checkboxWithTitle: "去除正文空行", target: nil, action: nil)

    private let contentWidth: CGFloat = 312

    private let opacityPresets: [Int] = [15, 35, 60, 90]

    private let boxPresets: [(title: String, w: CGFloat, h: CGFloat)] = [
        ("单行条", 440, 42),
        ("细长条", 520, 96),
        ("小方框", 360, 220),
        ("宽阅框", 540, 320)
    ]

    private let presetColors: [(name: String, hex: String)] = [
        ("纯黑", "#000000"),
        ("炭灰", "#3A3A3C"),
        ("中灰", "#7A7A7E"),
        ("浅灰", "#C7C7CC"),
        ("纯白", "#FFFFFF"),
        ("雾蓝", "#5B8DEF"),
        ("护眼绿", "#5E9E69"),
        ("暖纸色", "#C9A86A")
    ]

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: contentWidth + 32, height: 590))
        view = root

        let mainStack = NSStackView()
        mainStack.orientation = .vertical
        mainStack.alignment = .leading
        mainStack.spacing = 8
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(mainStack)

        NSLayoutConstraint.activate([
            mainStack.topAnchor.constraint(equalTo: root.topAnchor, constant: 12),
            mainStack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
            mainStack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            mainStack.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -12),
            mainStack.widthAnchor.constraint(equalToConstant: contentWidth)
        ])

        // 1. Header: book title + chapter & progress
        bookTitleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        bookTitleLabel.lineBreakMode = .byTruncatingMiddle
        chapterLabel.font = .systemFont(ofSize: 11)
        chapterLabel.textColor = .secondaryLabelColor
        chapterLabel.lineBreakMode = .byTruncatingTail

        let headerStack = NSStackView(views: [bookTitleLabel, chapterLabel])
        headerStack.orientation = .vertical
        headerStack.alignment = .leading
        headerStack.spacing = 2
        mainStack.addArrangedSubview(headerStack)

        // 2. Reader tools row
        let importBtn = makeButton("导入 TXT", action: #selector(handleImportFiles))
        let shelfBtn = makeButton("书架", action: #selector(handleOpenBookshelf))
        let tocBtn = makeButton("目录", action: #selector(handleOpenChapters))
        let searchBtn = makeButton("搜索", action: #selector(handleOpenSearch))

        let toolsRow = NSStackView(views: [importBtn, shelfBtn, tocBtn, searchBtn])
        toolsRow.orientation = .horizontal
        toolsRow.distribution = .fillEqually
        toolsRow.spacing = 6
        toolsRow.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        mainStack.addArrangedSubview(toolsRow)

        let prevBtn = makeButton("← 上一章", action: #selector(handlePrevChapter))
        let nextBtn = makeButton("下一章 →", action: #selector(handleNextChapter))
        let navRow = NSStackView(views: [prevBtn, nextBtn])
        navRow.orientation = .horizontal
        navRow.distribution = .fillEqually
        navRow.spacing = 6
        navRow.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        mainStack.addArrangedSubview(navRow)

        mainStack.addArrangedSubview(makeSeparator())

        // 3. Text transparency + quick presets
        textOpacitySlider.target = self
        textOpacitySlider.action = #selector(handleTextOpacityChanged)
        mainStack.addArrangedSubview(makeSliderRow(title: "文字透明度", slider: textOpacitySlider, valueLabel: textOpacityValue))

        let opacityPresetRow = NSStackView()
        opacityPresetRow.orientation = .horizontal
        opacityPresetRow.spacing = 6
        let opSpacer = NSTextField(labelWithString: "快捷档位")
        opSpacer.font = .systemFont(ofSize: 11)
        opSpacer.textColor = .tertiaryLabelColor
        opSpacer.widthAnchor.constraint(equalToConstant: 66).isActive = true
        opacityPresetRow.addArrangedSubview(opSpacer)

        let opPillStack = NSStackView()
        opPillStack.orientation = .horizontal
        opPillStack.distribution = .fillEqually
        opPillStack.spacing = 5
        for pct in opacityPresets {
            let btn = makeMiniButton("\(pct)%", action: #selector(handleOpacityPreset(_:)))
            btn.tag = pct
            opPillStack.addArrangedSubview(btn)
        }
        opacityPresetRow.addArrangedSubview(opPillStack)
        opacityPresetRow.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        mainStack.addArrangedSubview(opacityPresetRow)

        // 4. Font size + -/+ fine buttons
        fontSizeSlider.target = self
        fontSizeSlider.action = #selector(handleFontSizeChanged)
        let fontLabel = makeRowLabel("文字大小")
        fontSizeSlider.isContinuous = true
        fontSizeSlider.controlSize = .small
        let minusBtn = makeMiniButton("−", action: #selector(handleFontDecrease))
        minusBtn.widthAnchor.constraint(equalToConstant: 22).isActive = true
        let plusBtn = makeMiniButton("+", action: #selector(handleFontIncrease))
        plusBtn.widthAnchor.constraint(equalToConstant: 22).isActive = true
        fontSizeValue.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        fontSizeValue.textColor = .secondaryLabelColor
        fontSizeValue.alignment = .right
        fontSizeValue.widthAnchor.constraint(equalToConstant: 34).isActive = true

        let fontSizeRow = NSStackView(views: [fontLabel, fontSizeSlider, minusBtn, plusBtn, fontSizeValue])
        fontSizeRow.orientation = .horizontal
        fontSizeRow.alignment = .centerY
        fontSizeRow.spacing = 5
        fontSizeRow.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        mainStack.addArrangedSubview(fontSizeRow)

        // 5. Line spacing + Paragraph spacing + Font picker
        lineSpacingSlider.target = self
        lineSpacingSlider.action = #selector(handleLineSpacingChanged)
        mainStack.addArrangedSubview(makeSliderRow(title: "行间距", slider: lineSpacingSlider, valueLabel: lineSpacingValue))

        paragraphSpacingSlider.target = self
        paragraphSpacingSlider.action = #selector(handleParagraphSpacingChanged)
        mainStack.addArrangedSubview(makeSliderRow(title: "段间距", slider: paragraphSpacingSlider, valueLabel: paragraphSpacingValue))

        let fontStyleLabel = makeRowLabel("字体样式")
        fontPopup.controlSize = .small
        fontPopup.font = .systemFont(ofSize: 12)
        for preset in ReaderSettings.fontPresets {
            fontPopup.addItem(withTitle: preset.displayName)
        }
        fontPopup.target = self
        fontPopup.action = #selector(handleFontChanged)

        let fontRow = NSStackView(views: [fontStyleLabel, fontPopup])
        fontRow.orientation = .horizontal
        fontRow.alignment = .centerY
        fontRow.spacing = 8
        fontRow.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        mainStack.addArrangedSubview(fontRow)

        // 6. Text color swatches + custom ColorWell + Screen Eyedropper
        let colorLabel = makeRowLabel("文字颜色")

        let swatchStack = NSStackView()
        swatchStack.orientation = .horizontal
        swatchStack.spacing = 5
        swatchButtons = []
        for (idx, preset) in presetColors.enumerated() {
            let btn = NSButton(frame: NSRect(x: 0, y: 0, width: 17, height: 17))
            btn.title = ""
            btn.isBordered = false
            btn.wantsLayer = true
            btn.layer?.backgroundColor = NSColor.fromHex(preset.hex).cgColor
            btn.layer?.cornerRadius = 8.5
            btn.layer?.borderWidth = 1
            btn.layer?.borderColor = NSColor.separatorColor.cgColor
            btn.tag = idx
            btn.toolTip = preset.name
            btn.target = self
            btn.action = #selector(handlePresetColor(_:))
            btn.widthAnchor.constraint(equalToConstant: 17).isActive = true
            btn.heightAnchor.constraint(equalToConstant: 17).isActive = true
            swatchButtons.append(btn)
            swatchStack.addArrangedSubview(btn)
        }

        colorWell.colorWellStyle = .minimal
        colorWell.target = self
        colorWell.action = #selector(handleCustomColorChanged)
        colorWell.toolTip = "自定义颜色面板"
        colorWell.widthAnchor.constraint(equalToConstant: 26).isActive = true
        colorWell.heightAnchor.constraint(equalToConstant: 19).isActive = true

        let eyedropperBtn = makeMiniButton("吸管", action: #selector(handleEyedropper))
        eyedropperBtn.toolTip = "从屏幕任意位置吸取颜色"

        let colorRow = NSStackView(views: [colorLabel, swatchStack, colorWell, eyedropperBtn])
        colorRow.orientation = .horizontal
        colorRow.alignment = .centerY
        colorRow.spacing = 6
        colorRow.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        mainStack.addArrangedSubview(colorRow)

        mainStack.addArrangedSubview(makeSeparator())

        // 7. Overall Box Width & Height sliders + quick size presets
        boxWidthSlider.target = self
        boxWidthSlider.action = #selector(handleBoxWidthChanged)
        mainStack.addArrangedSubview(makeSliderRow(title: "框宽度", slider: boxWidthSlider, valueLabel: boxWidthValue))

        boxHeightSlider.target = self
        boxHeightSlider.action = #selector(handleBoxHeightChanged)
        mainStack.addArrangedSubview(makeSliderRow(title: "框高度", slider: boxHeightSlider, valueLabel: boxHeightValue))

        let sizePresetRow = NSStackView()
        sizePresetRow.orientation = .horizontal
        sizePresetRow.spacing = 6
        let sizeSpacer = NSTextField(labelWithString: "框体预设")
        sizeSpacer.font = .systemFont(ofSize: 11)
        sizeSpacer.textColor = .tertiaryLabelColor
        sizeSpacer.widthAnchor.constraint(equalToConstant: 66).isActive = true
        sizePresetRow.addArrangedSubview(sizeSpacer)

        let sizePillStack = NSStackView()
        sizePillStack.orientation = .horizontal
        sizePillStack.distribution = .fillEqually
        sizePillStack.spacing = 5
        for (idx, preset) in boxPresets.enumerated() {
            let btn = makeMiniButton(preset.title, action: #selector(handleBoxPreset(_:)))
            btn.tag = idx
            btn.toolTip = "\(Int(preset.w)) × \(Int(preset.h))"
            sizePillStack.addArrangedSubview(btn)
        }
        sizePresetRow.addArrangedSubview(sizePillStack)
        sizePresetRow.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        mainStack.addArrangedSubview(sizePresetRow)

        bgOpacitySlider.target = self
        bgOpacitySlider.action = #selector(handleBgOpacityChanged)
        mainStack.addArrangedSubview(makeSliderRow(title: "背景透明度", slider: bgOpacitySlider, valueLabel: bgOpacityValue))

        mainStack.addArrangedSubview(makeSeparator())

        // 8. Switches (3x2 grid)
        for cb in [alwaysOnTopCheck, allSpacesCheck, guideBorderCheck, clickThroughCheck, autoHideCheck, cleanBlankCheck] {
            cb.target = self
            cb.action = #selector(handleToggleChanged)
            cb.controlSize = .small
            cb.font = .systemFont(ofSize: 12)
        }

        let row1 = NSStackView(views: [alwaysOnTopCheck, allSpacesCheck])
        row1.orientation = .horizontal
        row1.distribution = .fillEqually
        row1.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true

        let row2 = NSStackView(views: [guideBorderCheck, clickThroughCheck])
        row2.orientation = .horizontal
        row2.distribution = .fillEqually
        row2.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true

        let row3 = NSStackView(views: [autoHideCheck, cleanBlankCheck])
        row3.orientation = .horizontal
        row3.distribution = .fillEqually
        row3.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true

        mainStack.addArrangedSubview(row1)
        mainStack.addArrangedSubview(row2)
        mainStack.addArrangedSubview(row3)

        // 8.5 Bind to specific application (auto-hide when switching out)
        let bindLabel = makeRowLabel("绑定应用")
        boundAppPopup.controlSize = .small
        boundAppPopup.font = .systemFont(ofSize: 12)
        boundAppPopup.target = self
        boundAppPopup.action = #selector(handleBoundAppSelected)
        boundAppPopup.setContentHuggingPriority(.defaultLow, for: .horizontal)
        boundAppPopup.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        bindCurrentBtn.bezelStyle = .rounded
        bindCurrentBtn.controlSize = .mini
        bindCurrentBtn.font = .systemFont(ofSize: 11)
        bindCurrentBtn.target = self
        bindCurrentBtn.action = #selector(handleBindCurrentApp)
        bindCurrentBtn.setContentHuggingPriority(.required, for: .horizontal)

        let bindRow = NSStackView(views: [bindLabel, boundAppPopup, bindCurrentBtn])
        bindRow.orientation = .horizontal
        bindRow.alignment = .centerY
        bindRow.spacing = 6
        bindRow.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        mainStack.addArrangedSubview(bindRow)

        boundStatusLabel.font = .systemFont(ofSize: 10.5)
        boundStatusLabel.textColor = .controlAccentColor
        boundStatusLabel.lineBreakMode = .byTruncatingMiddle
        boundStatusLabel.isHidden = true
        mainStack.addArrangedSubview(boundStatusLabel)

        mainStack.addArrangedSubview(makeSeparator())

        // 9. Footer buttons
        let hideBtn = makeButton("隐藏 / 显示 (⌘⌥B)", action: #selector(handleToggleVisibility))
        let quitBtn = makeButton("退出", action: #selector(handleQuit))
        let footerRow = NSStackView(views: [hideBtn, quitBtn])
        footerRow.orientation = .horizontal
        footerRow.distribution = .fillProportionally
        footerRow.spacing = 8
        footerRow.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        mainStack.addArrangedSubview(footerRow)

        let tip = NSTextField(labelWithString: "⌥+滚轮 调透明度 · ⌘+滚轮 调字号 · 拖边缘调框")
        tip.font = .systemFont(ofSize: 10.5)
        tip.textColor = .tertiaryLabelColor
        mainStack.addArrangedSubview(tip)
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        refreshUI()
    }

    func refreshUI() {
        let s = ReaderSettings.shared
        bookTitleLabel.stringValue = readerController?.document.title ?? "ClearRead"
        if let rc = readerController {
            let total = rc.document.chapters.count
            let idx = rc.currentChapterIndex + 1
            let pct = String(format: "%.1f%%", rc.overallProgressPercent)
            if total > 1 {
                chapterLabel.stringValue = "\(rc.currentChapterTitle) · \(idx)/\(total) · \(pct)"
            } else {
                chapterLabel.stringValue = "\(rc.currentChapterTitle) · \(pct)"
            }

            let frame = rc.window.frame
            boxWidthSlider.doubleValue = Double(min(max(frame.width, 140), 1200))
            boxWidthValue.stringValue = "\(Int(round(frame.width)))"
            boxHeightSlider.doubleValue = Double(min(max(frame.height, 36), 800))
            boxHeightValue.stringValue = "\(Int(round(frame.height)))"
        }

        textOpacitySlider.doubleValue = s.textOpacity
        textOpacityValue.stringValue = "\(Int(round(s.textOpacity * 100)))%"

        fontSizeSlider.doubleValue = s.fontSize
        fontSizeValue.stringValue = "\(Int(round(s.fontSize)))pt"

        lineSpacingSlider.doubleValue = s.lineSpacing
        lineSpacingValue.stringValue = String(format: "%.2f", s.lineSpacing)

        paragraphSpacingSlider.doubleValue = s.paragraphSpacing
        paragraphSpacingValue.stringValue = "\(Int(round(s.paragraphSpacing)))pt"

        bgOpacitySlider.doubleValue = s.backgroundOpacity
        bgOpacityValue.stringValue = "\(Int(round(s.backgroundOpacity * 100)))%"

        if let fontIdx = ReaderSettings.fontPresets.firstIndex(where: { $0.postScriptName == s.fontName }) {
            fontPopup.selectItem(at: fontIdx)
        } else {
            fontPopup.selectItem(at: 0)
        }

        colorWell.color = s.resolvedBaseTextColor
        updateSwatchSelectionHighlight()

        alwaysOnTopCheck.state = s.alwaysOnTop ? .on : .off
        allSpacesCheck.state = s.joinAllSpaces ? .on : .off
        guideBorderCheck.state = s.showGuideBorder ? .on : .off
        clickThroughCheck.state = s.clickThrough ? .on : .off
        autoHideCheck.state = s.autoHideOnMouseExit ? .on : .off
        cleanBlankCheck.state = s.cleanBlankLines ? .on : .off

        refreshBoundAppUI()
    }

    private func refreshBoundAppUI() {
        let s = ReaderSettings.shared
        let selfID = Bundle.main.bundleIdentifier ?? "local.clearread.app"
        let currentExternal = currentExternalAppProvider?()

        boundAppPopup.removeAllItems()

        let noneItem = NSMenuItem(title: "不绑定（全局显示）", action: nil, keyEquivalent: "")
        noneItem.representedObject = nil
        boundAppPopup.menu?.addItem(noneItem)
        boundAppPopup.menu?.addItem(NSMenuItem.separator())

        var seenIDs = Set<String>()
        var runningApps: [RunningAppInfo] = []

        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular else { continue }
            let name = app.localizedName ?? ""
            let id = app.bundleIdentifier ?? (name.isEmpty ? "" : "name:\(name)")
            guard !id.isEmpty, id != selfID, !seenIDs.contains(id) else { continue }
            seenIDs.insert(id)
            runningApps.append(RunningAppInfo(bundleID: id, name: name.isEmpty ? id : name, icon: app.icon))
        }

        runningApps.sort { lhs, rhs in
            if lhs.bundleID == currentExternal?.bundleID { return true }
            if rhs.bundleID == currentExternal?.bundleID { return false }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }

        var selectedItem: NSMenuItem = noneItem

        if let boundID = s.boundAppBundleID, !seenIDs.contains(boundID) {
            let savedName = s.boundAppName ?? boundID
            let offlineInfo = RunningAppInfo(bundleID: boundID, name: savedName, icon: nil)
            let offlineItem = NSMenuItem(title: "\(savedName)（未运行）", action: nil, keyEquivalent: "")
            offlineItem.representedObject = offlineInfo
            boundAppPopup.menu?.addItem(offlineItem)
            selectedItem = offlineItem
        }

        for appInfo in runningApps {
            let item = NSMenuItem(title: appInfo.name, action: nil, keyEquivalent: "")
            item.representedObject = appInfo
            if let icon = appInfo.icon?.copy() as? NSImage {
                icon.size = NSSize(width: 14, height: 14)
                item.image = icon
            }
            boundAppPopup.menu?.addItem(item)
            if appInfo.bundleID == s.boundAppBundleID {
                selectedItem = item
            }
        }

        boundAppPopup.select(selectedItem)

        if let boundID = s.boundAppBundleID {
            let name = s.boundAppName ?? boundID
            boundStatusLabel.stringValue = "已绑定「\(name)」· 切出该应用即自动隐藏"
            boundStatusLabel.isHidden = false

            if boundID == currentExternal?.bundleID {
                bindCurrentBtn.title = "取消绑定"
                bindCurrentBtn.toolTip = "取消应用绑定，恢复全局显示"
            } else {
                bindCurrentBtn.title = "绑定当前"
                bindCurrentBtn.toolTip = currentExternal.map { "改绑到当前应用「\($0.name)」" } ?? "绑定到刚才所在应用"
            }
        } else {
            boundStatusLabel.isHidden = true
            bindCurrentBtn.title = "绑定当前"
            bindCurrentBtn.toolTip = currentExternal.map { "一键绑定到「\($0.name)」" } ?? "绑定到刚才所在应用"
        }
        bindCurrentBtn.isEnabled = (s.boundAppBundleID != nil || currentExternal != nil)
    }

    private func updateSwatchSelectionHighlight() {
        let activeHex = ReaderSettings.shared.textColorHex.uppercased()
        for (idx, btn) in swatchButtons.enumerated() {
            let isSelected = presetColors[idx].hex.uppercased() == activeHex
            btn.layer?.borderWidth = isSelected ? 2.2 : 1.0
            btn.layer?.borderColor = isSelected
                ? NSColor.controlAccentColor.cgColor
                : NSColor.separatorColor.cgColor
        }
    }

    private func makeRowLabel(_ title: String) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 12)
        label.widthAnchor.constraint(equalToConstant: 66).isActive = true
        return label
    }

    private func makeButton(_ title: String, action: Selector) -> NSButton {
        let btn = NSButton(title: title, target: self, action: action)
        btn.bezelStyle = .rounded
        btn.controlSize = .small
        btn.font = .systemFont(ofSize: 12)
        return btn
    }

    private func makeMiniButton(_ title: String, action: Selector) -> NSButton {
        let btn = NSButton(title: title, target: self, action: action)
        btn.bezelStyle = .rounded
        btn.controlSize = .mini
        btn.font = .systemFont(ofSize: 11)
        return btn
    }

    private func makeSeparator() -> NSBox {
        let sep = NSBox()
        sep.boxType = .separator
        sep.translatesAutoresizingMaskIntoConstraints = false
        sep.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        return sep
    }

    private func makeSliderRow(title: String, slider: NSSlider, valueLabel: NSTextField) -> NSStackView {
        let label = makeRowLabel(title)

        slider.isContinuous = true
        slider.controlSize = .small

        valueLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        valueLabel.textColor = .secondaryLabelColor
        valueLabel.alignment = .right
        valueLabel.widthAnchor.constraint(equalToConstant: 42).isActive = true

        let row = NSStackView(views: [label, slider, valueLabel])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        return row
    }

    @objc private func handleImportFiles() { onImportFiles?() }
    @objc private func handleOpenBookshelf() { onOpenLibraryTab?(.bookshelf) }
    @objc private func handleOpenChapters() { onOpenLibraryTab?(.chapters) }
    @objc private func handleOpenSearch() { onOpenLibraryTab?(.search) }
    @objc private func handlePrevChapter() {
        readerController?.previousChapter()
        refreshUI()
    }
    @objc private func handleNextChapter() {
        readerController?.nextChapter()
        refreshUI()
    }
    @objc private func handleToggleVisibility() { onToggleVisibility?() }
    @objc private func handleQuit() { onQuit?() }

    @objc private func handleTextOpacityChanged() {
        ReaderSettings.shared.textOpacity = textOpacitySlider.doubleValue
        textOpacityValue.stringValue = "\(Int(round(ReaderSettings.shared.textOpacity * 100)))%"
    }

    @objc private func handleOpacityPreset(_ sender: NSButton) {
        let val = Double(sender.tag) / 100.0
        ReaderSettings.shared.textOpacity = val
        textOpacitySlider.doubleValue = val
        textOpacityValue.stringValue = "\(sender.tag)%"
    }

    @objc private func handleFontSizeChanged() {
        ReaderSettings.shared.fontSize = round(fontSizeSlider.doubleValue)
        fontSizeValue.stringValue = "\(Int(ReaderSettings.shared.fontSize))pt"
    }

    @objc private func handleFontDecrease() {
        ReaderSettings.shared.fontSize -= 1
        fontSizeSlider.doubleValue = ReaderSettings.shared.fontSize
        fontSizeValue.stringValue = "\(Int(ReaderSettings.shared.fontSize))pt"
    }

    @objc private func handleFontIncrease() {
        ReaderSettings.shared.fontSize += 1
        fontSizeSlider.doubleValue = ReaderSettings.shared.fontSize
        fontSizeValue.stringValue = "\(Int(ReaderSettings.shared.fontSize))pt"
    }

    @objc private func handleLineSpacingChanged() {
        ReaderSettings.shared.lineSpacing = lineSpacingSlider.doubleValue
        lineSpacingValue.stringValue = String(format: "%.2f", ReaderSettings.shared.lineSpacing)
    }

    @objc private func handleParagraphSpacingChanged() {
        let val = round(paragraphSpacingSlider.doubleValue)
        ReaderSettings.shared.paragraphSpacing = val
        paragraphSpacingValue.stringValue = "\(Int(val))pt"
    }

    @objc private func handleBoxWidthChanged() {
        let w = round(boxWidthSlider.doubleValue)
        boxWidthValue.stringValue = "\(Int(w))"
        readerController?.setBoxSize(width: CGFloat(w), showTemporaryBorder: true)
    }

    @objc private func handleBoxHeightChanged() {
        let h = round(boxHeightSlider.doubleValue)
        boxHeightValue.stringValue = "\(Int(h))"
        readerController?.setBoxSize(height: CGFloat(h), showTemporaryBorder: true)
    }

    @objc private func handleBoxPreset(_ sender: NSButton) {
        let idx = sender.tag
        guard idx >= 0 && idx < boxPresets.count else { return }
        let preset = boxPresets[idx]
        readerController?.setBoxSize(width: preset.w, height: preset.h, showTemporaryBorder: true)
        boxWidthSlider.doubleValue = Double(preset.w)
        boxWidthValue.stringValue = "\(Int(preset.w))"
        boxHeightSlider.doubleValue = Double(preset.h)
        boxHeightValue.stringValue = "\(Int(preset.h))"
    }

    @objc private func handleBgOpacityChanged() {
        let val = bgOpacitySlider.doubleValue < 0.02 ? 0.0 : bgOpacitySlider.doubleValue
        ReaderSettings.shared.backgroundOpacity = val
        bgOpacityValue.stringValue = "\(Int(round(val * 100)))%"
    }

    @objc private func handleFontChanged() {
        let idx = fontPopup.indexOfSelectedItem
        guard idx >= 0 && idx < ReaderSettings.fontPresets.count else { return }
        ReaderSettings.shared.fontName = ReaderSettings.fontPresets[idx].postScriptName
    }

    @objc private func handlePresetColor(_ sender: NSButton) {
        let hex = presetColors[sender.tag].hex
        ReaderSettings.shared.textColorHex = hex
        colorWell.color = NSColor.fromHex(hex)
        updateSwatchSelectionHighlight()
    }

    @objc private func handleCustomColorChanged() {
        NSColorPanel.shared.level = .floating
        NSColorPanel.shared.showsAlpha = false
        ReaderSettings.shared.textColorHex = colorWell.color.toHexString()
        updateSwatchSelectionHighlight()
    }

    @objc private func handleEyedropper() {
        let sampler = NSColorSampler()
        sampler.show { [weak self] selectedColor in
            guard let color = selectedColor else { return }
            DispatchQueue.main.async {
                let hex = color.toHexString()
                ReaderSettings.shared.textColorHex = hex
                self?.colorWell.color = NSColor.fromHex(hex)
                self?.updateSwatchSelectionHighlight()
            }
        }
    }

    @objc private func handleToggleChanged() {
        let s = ReaderSettings.shared
        s.alwaysOnTop = (alwaysOnTopCheck.state == .on)
        s.joinAllSpaces = (allSpacesCheck.state == .on)
        s.showGuideBorder = (guideBorderCheck.state == .on)
        s.clickThrough = (clickThroughCheck.state == .on)
        s.autoHideOnMouseExit = (autoHideCheck.state == .on)
        s.cleanBlankLines = (cleanBlankCheck.state == .on)
    }

    @objc private func handleBoundAppSelected() {
        if let info = boundAppPopup.selectedItem?.representedObject as? RunningAppInfo {
            ReaderSettings.shared.setBoundApp(bundleID: info.bundleID, name: info.name)
        } else {
            ReaderSettings.shared.setBoundApp(bundleID: nil, name: nil)
        }
        refreshBoundAppUI()
        onBindingChanged?()
    }

    @objc private func handleBindCurrentApp() {
        let currentExternal = currentExternalAppProvider?()
        if let boundID = ReaderSettings.shared.boundAppBundleID,
           boundID == currentExternal?.bundleID {
            ReaderSettings.shared.setBoundApp(bundleID: nil, name: nil)
        } else if let ext = currentExternal {
            ReaderSettings.shared.setBoundApp(bundleID: ext.bundleID, name: ext.name)
        }
        refreshBoundAppUI()
        onBindingChanged?()
    }
}
