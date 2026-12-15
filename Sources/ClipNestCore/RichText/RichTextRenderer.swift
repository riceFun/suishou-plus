import AppKit

/// 富文本排版支持：HTML → NSAttributedString（仅本地解析，不加载任何远程资源）。
public enum RichTextRenderer {
    /// 链接色：与 App 主题一致的珊瑚色（深浅色模式自适应）
    public static let linkColor = NSColor(name: nil) { appearance in
        switch appearance.bestMatch(from: [.darkAqua, .aqua]) {
        case .darkAqua:
            return NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.42, alpha: 1)
        default:
            return NSColor(calibratedRed: 0.86, green: 0.27, blue: 0.13, alpha: 1)
        }
    }

    private static let cache: NSCache<NSString, NSAttributedString> = {
        let cache = NSCache<NSString, NSAttributedString>()
        cache.countLimit = 40
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()

    /// 把保存的 HTML 片段渲染成富文本；解析失败返回 nil（调用方退回纯文本显示）。
    public static func attributedString(html: String) -> NSAttributedString? {
        let key = "\(html.count)-\(html.hashValue)" as NSString
        if let cached = cache.object(forKey: key) { return cached }

        guard let data = html.data(using: .utf8) else { return nil }
        guard let raw = try? NSAttributedString(
            data: data,
            options: [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue,
            ],
            documentAttributes: nil
        ) else { return nil }

        let normalized = normalize(raw)
        cache.setObject(normalized, forKey: key, cost: normalized.length * 32)
        return normalized
    }

    /// 编辑用：纯文本 → 与详情页纯文本预览一致的富文本属性串
    public static func plainAttributed(_ text: String) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 5
        return NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont.systemFont(ofSize: 14),
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: style,
            ]
        )
    }

    /// 编辑后保存：富文本属性串 → HTML 快照
    public static func html(from attributed: NSAttributedString) -> String? {
        guard attributed.length > 0 else { return nil }
        guard let data = try? attributed.data(
            from: NSRange(location: 0, length: attributed.length),
            documentAttributes: [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue,
            ]
        ) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// 只有 RTF 的剪贴板来源：转成 HTML 后再统一按 HTML 保存与渲染。
    public static func html(fromRTF rtf: Data) -> String? {
        guard let attributed = try? NSAttributedString(
            data: rtf,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        ) else { return nil }
        guard let data = try? attributed.data(
            from: NSRange(location: 0, length: attributed.length),
            documentAttributes: [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue,
            ]
        ) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// 保留字号层级、粗体、斜体、等宽与链接，但字体统一成系统字体，颜色映射成系统语义色以适配深浅色模式。
    private static func normalize(_ input: NSAttributedString) -> NSAttributedString {
        let result = NSMutableAttributedString(attributedString: input)
        let full = NSRange(location: 0, length: result.length)
        guard full.length > 0 else { return result }
        let manager = NSFontManager.shared

        result.enumerateAttributes(in: full, options: []) { attrs, range, _ in
            let isLink = attrs[.link] != nil

            if let font = attrs[.font] as? NSFont {
                let traits = manager.traits(of: font)
                let symbolic = font.fontDescriptor.symbolicTraits
                // HTML 导入默认 12pt，整体略放大到接近正文 14pt 的观感
                let size = min(max(font.pointSize * 1.15, 12), 34)
                let replacement: NSFont
                if symbolic.contains(.monoSpace) {
                    replacement = .monospacedSystemFont(
                        ofSize: min(max(font.pointSize, 11), 20),
                        weight: traits.contains(.boldFontMask) ? .bold : .regular
                    )
                } else if traits.contains(.boldFontMask) {
                    replacement = .systemFont(ofSize: size, weight: .bold)
                } else if traits.contains(.italicFontMask) {
                    replacement = manager.convert(NSFont.systemFont(ofSize: size), toHaveTrait: .italicFontMask)
                } else {
                    replacement = .systemFont(ofSize: size)
                }
                result.addAttribute(.font, value: replacement, range: range)
            }

            if isLink {
                result.addAttribute(.foregroundColor, value: linkColor, range: range)
            } else if let color = attrs[.foregroundColor] as? NSColor,
                      let rgb = color.usingColorSpace(.deviceRGB) {
                let brightness = 0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent
                // 深色文字改成 labelColor，避免深色模式下看不清
                if brightness < 0.45 {
                    result.addAttribute(.foregroundColor, value: NSColor.labelColor, range: range)
                }
            } else {
                result.addAttribute(.foregroundColor, value: NSColor.labelColor, range: range)
            }
        }
        return result
    }
}
