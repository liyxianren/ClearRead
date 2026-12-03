import Cocoa

struct BookProgress: Codable {
    var chapterIndex: Int
    var scrollFraction: Double
}

struct BookshelfItem: Codable, Equatable {
    let filePath: String
    var title: String
    var chapterCount: Int
    var lastChapterIndex: Int
    var lastChapterTitle: String
    var lastScrollFraction: Double
    var lastReadAt: Date

    var progressPercent: Double {
        guard chapterCount > 0 else { return 0 }
        let raw = (Double(lastChapterIndex) + lastScrollFraction) / Double(chapterCount)
        return min(max(raw * 100.0, 0.0), 100.0)
    }
}

struct FontPreset {
    let displayName: String
    let postScriptName: String
}

final class ReaderSettings {
    static let shared = ReaderSettings()

    static let fontPresets: [FontPreset] = [
        FontPreset(displayName: "苹方 · 常规", postScriptName: "PingFangSC-Regular"),
        FontPreset(displayName: "苹方 · 细体", postScriptName: "PingFangSC-Light"),
        FontPreset(displayName: "苹方 · 中等", postScriptName: "PingFangSC-Medium"),
        FontPreset(displayName: "宋体 · 简", postScriptName: "STSongti-SC-Regular"),
        FontPreset(displayName: "楷体 · 简", postScriptName: "STKaitiSC-Regular"),
        FontPreset(displayName: "等宽 · Menlo", postScriptName: "Menlo-Regular")
    ]

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let textOpacity = "textOpacity"
        static let backgroundOpacity = "backgroundOpacity"
        static let fontSize = "fontSize"
        static let lineSpacing = "lineSpacing"
        static let paragraphSpacing = "paragraphSpacing"
        static let fontName = "fontName"
        static let textColorHex = "textColorHex"
        static let backgroundColorHex = "backgroundColorHex"
        static let alwaysOnTop = "alwaysOnTop"
        static let joinAllSpaces = "joinAllSpaces"
        static let showGuideBorder = "showGuideBorder"
        static let clickThrough = "clickThrough"
        static let autoHideOnMouseExit = "autoHideOnMouseExit"
        static let cleanBlankLines = "cleanBlankLines"
        static let boundAppBundleID = "boundAppBundleID"
        static let boundAppName = "boundAppName"
        static let windowFrame = "windowFrame"
        static let lastFilePath = "lastFilePath"
        static let progressMap = "progressMap"
        static let bookshelf = "bookshelf"
    }

    var onChange: (() -> Void)?
    var onBookshelfChange: (() -> Void)?

    var textOpacity: Double {
        get { defaults.object(forKey: Keys.textOpacity) as? Double ?? 0.55 }
        set {
            defaults.set(min(max(newValue, 0.02), 1.0), forKey: Keys.textOpacity)
            onChange?()
        }
    }

    var backgroundOpacity: Double {
        get { defaults.object(forKey: Keys.backgroundOpacity) as? Double ?? 0.0 }
        set {
            defaults.set(min(max(newValue, 0.0), 0.9), forKey: Keys.backgroundOpacity)
            onChange?()
        }
    }

    var fontSize: Double {
        get { defaults.object(forKey: Keys.fontSize) as? Double ?? 16.0 }
        set {
            defaults.set(min(max(newValue, 10.0), 48.0), forKey: Keys.fontSize)
            onChange?()
        }
    }

    var lineSpacing: Double {
        get { defaults.object(forKey: Keys.lineSpacing) as? Double ?? 1.15 }
        set {
            defaults.set(min(max(newValue, 0.55), 4.0), forKey: Keys.lineSpacing)
            onChange?()
        }
    }

    var paragraphSpacing: Double {
        get { defaults.object(forKey: Keys.paragraphSpacing) as? Double ?? 2.0 }
        set {
            defaults.set(min(max(newValue, 0.0), 40.0), forKey: Keys.paragraphSpacing)
            onChange?()
        }
    }

    var fontName: String {
        get { defaults.string(forKey: Keys.fontName) ?? "PingFangSC-Regular" }
        set {
            defaults.set(newValue, forKey: Keys.fontName)
            onChange?()
        }
    }

    var textColorHex: String {
        get { defaults.string(forKey: Keys.textColorHex) ?? "#3A3A3C" }
        set {
            defaults.set(newValue, forKey: Keys.textColorHex)
            onChange?()
        }
    }

    var backgroundColorHex: String {
        get { defaults.string(forKey: Keys.backgroundColorHex) ?? "#1C1C1E" }
        set {
            defaults.set(newValue, forKey: Keys.backgroundColorHex)
            onChange?()
        }
    }

    var alwaysOnTop: Bool {
        get { defaults.object(forKey: Keys.alwaysOnTop) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Keys.alwaysOnTop)
            onChange?()
        }
    }

    var joinAllSpaces: Bool {
        get { defaults.object(forKey: Keys.joinAllSpaces) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Keys.joinAllSpaces)
            onChange?()
        }
    }

    var showGuideBorder: Bool {
        get { defaults.object(forKey: Keys.showGuideBorder) as? Bool ?? false }
        set {
            defaults.set(newValue, forKey: Keys.showGuideBorder)
            onChange?()
        }
    }

    var clickThrough: Bool {
        get { defaults.object(forKey: Keys.clickThrough) as? Bool ?? false }
        set {
            defaults.set(newValue, forKey: Keys.clickThrough)
            onChange?()
        }
    }

    var autoHideOnMouseExit: Bool {
        get { defaults.object(forKey: Keys.autoHideOnMouseExit) as? Bool ?? false }
        set {
            defaults.set(newValue, forKey: Keys.autoHideOnMouseExit)
            onChange?()
        }
    }

    var cleanBlankLines: Bool {
        get { defaults.object(forKey: Keys.cleanBlankLines) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Keys.cleanBlankLines)
            onChange?()
        }
    }

    var boundAppBundleID: String? {
        get {
            let val = defaults.string(forKey: Keys.boundAppBundleID)
            return (val?.isEmpty == false) ? val : nil
        }
        set {
            if let val = newValue, !val.isEmpty {
                defaults.set(val, forKey: Keys.boundAppBundleID)
            } else {
                defaults.removeObject(forKey: Keys.boundAppBundleID)
                defaults.removeObject(forKey: Keys.boundAppName)
            }
            onChange?()
        }
    }

    var boundAppName: String? {
        get { defaults.string(forKey: Keys.boundAppName) }
        set {
            if let val = newValue, !val.isEmpty {
                defaults.set(val, forKey: Keys.boundAppName)
            } else {
                defaults.removeObject(forKey: Keys.boundAppName)
            }
        }
    }

    func setBoundApp(bundleID: String?, name: String?) {
        if let id = bundleID, !id.isEmpty {
            defaults.set(id, forKey: Keys.boundAppBundleID)
            defaults.set(name ?? id, forKey: Keys.boundAppName)
        } else {
            defaults.removeObject(forKey: Keys.boundAppBundleID)
            defaults.removeObject(forKey: Keys.boundAppName)
        }
        onChange?()
    }

    var savedWindowFrame: NSRect? {
        get {
            guard let str = defaults.string(forKey: Keys.windowFrame) else { return nil }
            let rect = NSRectFromString(str)
            return rect.width >= 120 && rect.height >= 36 ? rect : nil
        }
        set {
            if let rect = newValue {
                defaults.set(NSStringFromRect(rect), forKey: Keys.windowFrame)
            }
        }
    }

    var lastFilePath: String? {
        get { defaults.string(forKey: Keys.lastFilePath) }
        set { defaults.set(newValue, forKey: Keys.lastFilePath) }
    }

    var resolvedFont: NSFont {
        if let custom = NSFont(name: fontName, size: CGFloat(fontSize)) {
            return custom
        }
        return NSFont.systemFont(ofSize: CGFloat(fontSize), weight: .regular)
    }

    var resolvedTextColor: NSColor {
        NSColor.fromHex(textColorHex).withAlphaComponent(CGFloat(textOpacity))
    }

    var resolvedBaseTextColor: NSColor {
        NSColor.fromHex(textColorHex)
    }

    var resolvedBackgroundColor: NSColor {
        NSColor.fromHex(backgroundColorHex).withAlphaComponent(CGFloat(backgroundOpacity))
    }

    // MARK: - Reading Progress

    func progress(for filePath: String) -> BookProgress? {
        guard let data = defaults.data(forKey: Keys.progressMap),
              let map = try? JSONDecoder().decode([String: BookProgress].self, from: data) else {
            return nil
        }
        return map[filePath]
    }

    func saveProgress(_ progress: BookProgress, for filePath: String) {
        var map: [String: BookProgress] = [:]
        if let data = defaults.data(forKey: Keys.progressMap),
           let decoded = try? JSONDecoder().decode([String: BookProgress].self, from: data) {
            map = decoded
        }
        map[filePath] = progress
        if let encoded = try? JSONEncoder().encode(map) {
            defaults.set(encoded, forKey: Keys.progressMap)
        }
    }

    // MARK: - Bookshelf

    var bookshelf: [BookshelfItem] {
        get {
            guard let data = defaults.data(forKey: Keys.bookshelf),
                  let list = try? JSONDecoder().decode([BookshelfItem].self, from: data) else {
                return []
            }
            return list.sorted { $0.lastReadAt > $1.lastReadAt }
        }
        set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                defaults.set(encoded, forKey: Keys.bookshelf)
                onBookshelfChange?()
            }
        }
    }

    func upsertBookshelf(
        filePath: String,
        title: String,
        chapterCount: Int,
        chapterIndex: Int,
        chapterTitle: String,
        scrollFraction: Double,
        touchReadDate: Bool = true
    ) {
        guard !filePath.isEmpty else { return }
        var list = bookshelf
        if let idx = list.firstIndex(where: { $0.filePath == filePath }) {
            var item = list[idx]
            item.title = title
            item.chapterCount = chapterCount
            item.lastChapterIndex = chapterIndex
            item.lastChapterTitle = chapterTitle
            item.lastScrollFraction = scrollFraction
            if touchReadDate {
                item.lastReadAt = Date()
            }
            list[idx] = item
        } else {
            list.append(BookshelfItem(
                filePath: filePath,
                title: title,
                chapterCount: chapterCount,
                lastChapterIndex: chapterIndex,
                lastChapterTitle: chapterTitle,
                lastScrollFraction: scrollFraction,
                lastReadAt: Date()
            ))
        }
        bookshelf = list
    }

    func removeFromBookshelf(filePath: String) {
        var list = bookshelf
        list.removeAll { $0.filePath == filePath }
        bookshelf = list
    }
}

extension NSColor {
    static func fromHex(_ hex: String) -> NSColor {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return NSColor(calibratedRed: 0.23, green: 0.23, blue: 0.24, alpha: 1.0)
        }
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        return NSColor(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }

    func toHexString() -> String {
        guard let rgb = usingColorSpace(.sRGB) else { return "#3A3A3C" }
        let r = Int(round(rgb.redComponent * 255))
        let g = Int(round(rgb.greenComponent * 255))
        let b = Int(round(rgb.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
