import Foundation
import AppKit
import UniformTypeIdentifiers

public enum PasteboardPayload {
    case text(String)
    case url(URL, title: String?)
    case image(Data, caption: String)
}

extension String {
    public var trimmedNonEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// 从剪贴板识别可收藏的内容：图片 > 图片文件 > 网址 > 文案。
public enum PasteboardReader {
    public static func read(from pasteboard: NSPasteboard = .general) -> PasteboardPayload? {
        // 1) Finder 里复制的文件
        if let fileURL = singleFileURL(pasteboard) {
            if isImageFile(fileURL), let data = try? Data(contentsOf: fileURL) {
                return .image(data, caption: fileURL.deletingPathExtension().lastPathComponent)
            }
            if let type = UTType(filenameExtension: fileURL.pathExtension), type.conforms(to: .text),
               let text = try? String(contentsOf: fileURL, encoding: .utf8), let clean = text.trimmedNonEmpty {
                return .text(clean)
            }
            return nil
        }

        // 2) 剪贴板里的图片数据
        if let data = imageData(from: pasteboard) {
            return .image(data, caption: captionForImage(pasteboard))
        }

        // 3) 网址
        if let info = urlInfo(from: pasteboard) {
            return .url(info.url, title: info.title)
        }

        // 4) 纯文本
        if let text = pasteboard.string(forType: .string)?.trimmedNonEmpty {
            return .text(text)
        }
        return nil
    }

    // MARK: - 图片

    private static func imageData(from pasteboard: NSPasteboard) -> Data? {
        if let png = pasteboard.data(forType: .png) { return png }
        if let tiff = pasteboard.data(forType: .tiff) { return tiff }
        let jpeg = NSPasteboard.PasteboardType("public.jpeg")
        if let data = pasteboard.data(forType: jpeg) { return data }
        return nil
    }

    private static func captionForImage(_ pasteboard: NSPasteboard) -> String {
        let nameType = NSPasteboard.PasteboardType("public.url-name")
        if let name = pasteboard.string(forType: nameType)?.trimmedNonEmpty, !looksLikeURL(name) {
            return String(name.prefix(200))
        }
        if let text = pasteboard.string(forType: .string)?.trimmedNonEmpty, !looksLikeURL(text) {
            return String(text.prefix(200))
        }
        return ""
    }

    private static func singleFileURL(_ pasteboard: NSPasteboard) -> URL? {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL],
              urls.count == 1, let first = urls.first else { return nil }
        return first
    }

    private static func isImageFile(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return type.conforms(to: .image)
    }

    // MARK: - 网址

    private struct URLInfo {
        let url: URL
        let title: String?
    }

    private static func urlInfo(from pasteboard: NSPasteboard) -> URLInfo? {
        let urlNameType = NSPasteboard.PasteboardType("public.url-name")
        let rawTitle = pasteboard.string(forType: urlNameType)?.trimmedNonEmpty
        let title = rawTitle.flatMap { looksLikeURL($0) ? nil : $0 }

        if let raw = pasteboard.string(forType: .URL)?.trimmedNonEmpty, let url = validWebURL(raw) {
            return URLInfo(url: url, title: title)
        }
        if let raw = pasteboard.string(forType: .string)?.trimmedNonEmpty, let url = validWebURL(raw) {
            return URLInfo(url: url, title: title)
        }
        return nil
    }

    static func validWebURL(_ raw: String) -> URL? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        guard let url = URL(string: text),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    private static func looksLikeURL(_ text: String) -> Bool {
        validWebURL(text) != nil
    }
}
