import Foundation

struct NovelChapter {
    let title: String
    let content: String
}

struct SearchHit {
    let chapterIndex: Int
    let chapterTitle: String
    let utf16Range: NSRange
    let snippet: String
    let matchRangeInSnippet: NSRange
}

final class NovelDocument {
    let filePath: String
    let title: String
    let chapters: [NovelChapter]

    init(filePath: String, title: String, chapters: [NovelChapter]) {
        self.filePath = filePath
        self.title = title
        self.chapters = chapters
    }

    func displayContent(for chapterIndex: Int, cleanBlankLines: Bool) -> String {
        guard chapterIndex >= 0 && chapterIndex < chapters.count else { return "" }
        let raw = chapters[chapterIndex].content
        let body = cleanBlankLines ? Self.tidyBlankLines(raw) : raw
        if chapters.count > 1 {
            if chapterIndex + 1 < chapters.count {
                return body + "\n\n─── 本章完 · 继续下滑或按 → 进入下一章 ───"
            } else {
                return body + "\n\n─── 全文完 ───"
            }
        }
        return body
    }

    func overallProgressPercent(chapterIndex: Int, scrollFraction: Double) -> Double {
        guard !chapters.isEmpty else { return 0 }
        let clampedChapter = min(max(chapterIndex, 0), chapters.count - 1)
        let clampedFraction = min(max(scrollFraction, 0), 1)
        let pct = (Double(clampedChapter) + clampedFraction) / Double(chapters.count) * 100.0
        return min(max(pct, 0), 100)
    }

    func search(query: String, cleanBlankLines: Bool, maxResults: Int = 300) -> (hits: [SearchHit], truncated: Bool) {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return ([], false) }

        var hits: [SearchHit] = []
        hits.reserveCapacity(min(maxResults, 64))
        var truncated = false

        for (chapterIndex, chapter) in chapters.enumerated() {
            let text = displayContent(for: chapterIndex, cleanBlankLines: cleanBlankLines)
            let nsText = text as NSString
            var searchLocation = 0
            let totalLength = nsText.length

            while searchLocation < totalLength {
                let searchRange = NSRange(location: searchLocation, length: totalLength - searchLocation)
                let found = nsText.range(of: keyword, options: [.caseInsensitive], range: searchRange)
                if found.location == NSNotFound {
                    break
                }

                if hits.count >= maxResults {
                    truncated = true
                    return (hits, truncated)
                }

                // Extract compact surrounding snippet
                let contextBefore = 14
                let contextAfter = 28
                let snippetStart = max(0, found.location - contextBefore)
                let snippetEnd = min(totalLength, found.location + found.length + contextAfter)
                let rawSnippet = nsText.substring(with: NSRange(location: snippetStart, length: snippetEnd - snippetStart))

                let prefixEllipsis = snippetStart > 0 ? "…" : ""
                let suffixEllipsis = snippetEnd < totalLength ? "…" : ""

                // Replace newlines with spaces cleanly preserving UTF-16 length 1:1
                let singleLine = rawSnippet
                    .replacingOccurrences(of: "\n", with: " ")
                    .replacingOccurrences(of: "\t", with: " ")
                let finalSnippet = prefixEllipsis + singleLine + suffixEllipsis
                let matchInSnippet = NSRange(
                    location: (prefixEllipsis as NSString).length + (found.location - snippetStart),
                    length: found.length
                )

                hits.append(SearchHit(
                    chapterIndex: chapterIndex,
                    chapterTitle: chapter.title,
                    utf16Range: found,
                    snippet: finalSnippet,
                    matchRangeInSnippet: matchInSnippet
                ))

                searchLocation = found.location + max(found.length, 1)
            }
        }

        return (hits, truncated)
    }

    static func tidyBlankLines(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        var result: [String] = []
        result.reserveCapacity(lines.count)

        for line in lines {
            let trimmedRight = line.replacingOccurrences(of: #"[ \t]+$"#, with: "", options: .regularExpression)
            if !trimmedRight.trimmingCharacters(in: .whitespaces).isEmpty {
                result.append(trimmedRight)
            }
        }
        return result.joined(separator: "\n")
    }

    static func load(from url: URL) throws -> NovelDocument {
        let data = try Data(contentsOf: url)
        let rawText = decodeText(from: data)
        let normalized = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        let bookTitle = url.deletingPathExtension().lastPathComponent
        let chapters = parseChapters(from: normalized, fallbackTitle: bookTitle)
        return NovelDocument(filePath: url.path, title: bookTitle, chapters: chapters)
    }

    static func welcomeSample() -> NovelDocument {
        let text = """
        欢迎使用 ClearRead（纯文字透明阅读器）

        这个窗口默认没有任何背景页面、边框或标题栏，屏幕上只保留半透明的小说文字。

        常用操作：
        • 导入小说：直接把一个或多个 .txt 文件拖到这里，或右键点「导入 TXT」/ 打开「书架 (⌘B)」
        • 全文搜索：按 ⌘F 或右键点「搜索」，在整本小说正文里检索关键词并精准跳到对应行
        • 章节目录：按 ⌘L 或右键点「目录」，支持章名搜索与正/倒序切换
        • 移动 & 调框大小：拖动文字区域移动，拖动四边或四角调框大小（松手边框即隐身）
        • 调透明度 & 字号：右键或点 Mac 顶部菜单栏图标，实时滑动调节
        • 摸鱼快捷键：⌘⌥B 全局老板键隐藏/显示；⌘⌥T 鼠标穿透；支持「移出自动隐藏」
        """
        return NovelDocument(
            filePath: "",
            title: "使用说明（未打开小说）",
            chapters: [NovelChapter(title: "使用说明", content: text)]
        )
    }

    private static func decodeText(from data: Data) -> String {
        if data.starts(with: [0xEF, 0xBB, 0xBF]),
           let str = String(data: data.dropFirst(3), encoding: .utf8) {
            return str
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
           let str = String(data: data, encoding: .utf16) {
            return str
        }
        if let str = String(data: data, encoding: .utf8) {
            return str
        }

        let gb18030 = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        )
        if let str = String(data: data, encoding: String.Encoding(rawValue: gb18030)) {
            return str
        }

        let big5 = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.big5.rawValue)
        )
        if let str = String(data: data, encoding: String.Encoding(rawValue: big5)) {
            return str
        }

        if let str = String(data: data, encoding: .utf16) {
            return str
        }
        return String(decoding: data, as: UTF8.self)
    }

    private static func parseChapters(from text: String, fallbackTitle: String) -> [NovelChapter] {
        let lines = text.components(separatedBy: "\n")

        let pattern = #"^\s*(?:第[零一二三四五六七八九十百千万两〇0-9]{1,9}[章节回卷集部篇](?:[\s　:：\-—·\.、].*)?|楔子(?:[\s　:：].*)?|序章(?:[\s　:：].*)?|引子(?:[\s　:：].*)?|番外(?:[\s　:：].*)?|尾声(?:[\s　:：].*)?|[Cc]hapter\s+\d+.*)$"#
        let regex = try? NSRegularExpression(pattern: pattern, options: [])

        var headingIndices: [(lineIndex: Int, title: String)] = []
        for (idx, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, trimmed.count <= 60 else { continue }
            let nsLine = trimmed as NSString
            let range = NSRange(location: 0, length: nsLine.length)
            if regex?.firstMatch(in: trimmed, options: [], range: range) != nil {
                headingIndices.append((idx, trimmed))
            }
        }

        if headingIndices.count >= 2 {
            var chapters: [NovelChapter] = []

            if headingIndices[0].lineIndex > 0 {
                let preface = lines[0..<headingIndices[0].lineIndex]
                    .joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !preface.isEmpty {
                    chapters.append(NovelChapter(title: "前言 / 简介", content: preface))
                }
            }

            for i in 0..<headingIndices.count {
                let start = headingIndices[i].lineIndex
                let end = (i + 1 < headingIndices.count) ? headingIndices[i + 1].lineIndex : lines.count
                let body = lines[start..<end]
                    .joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !body.isEmpty {
                    chapters.append(NovelChapter(title: headingIndices[i].title, content: body))
                }
            }

            if !chapters.isEmpty {
                return splitOversizedChapters(chapters)
            }
        }

        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.count <= 20_000 {
            return [NovelChapter(title: fallbackTitle, content: cleaned.isEmpty ? "（空文件）" : cleaned)]
        }

        return chunkByLength(lines: lines, targetLength: 10_000, prefix: fallbackTitle)
    }

    private static func splitOversizedChapters(_ chapters: [NovelChapter]) -> [NovelChapter] {
        var result: [NovelChapter] = []
        for ch in chapters {
            if ch.content.count <= 25_000 {
                result.append(ch)
            } else {
                let subLines = ch.content.components(separatedBy: "\n")
                let chunks = chunkByLength(lines: subLines, targetLength: 12_000, prefix: ch.title)
                result.append(contentsOf: chunks)
            }
        }
        return result
    }

    private static func chunkByLength(lines: [String], targetLength: Int, prefix: String) -> [NovelChapter] {
        var chunks: [NovelChapter] = []
        var buffer: [String] = []
        var currentCount = 0
        var sectionIndex = 1

        for line in lines {
            buffer.append(line)
            currentCount += line.count + 1
            if currentCount >= targetLength {
                let body = buffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                if !body.isEmpty {
                    chunks.append(NovelChapter(title: "\(prefix) (\(sectionIndex))", content: body))
                    sectionIndex += 1
                }
                buffer.removeAll(keepingCapacity: true)
                currentCount = 0
            }
        }

        let remainder = buffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !remainder.isEmpty {
            chunks.append(NovelChapter(title: "\(prefix) (\(sectionIndex))", content: remainder))
        }

        return chunks.isEmpty ? [NovelChapter(title: prefix, content: "（空文件）")] : chunks
    }
}
