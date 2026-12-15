import AppKit
import ClipNestCore

/// 系统"服务"（右键 ▸ 服务）的接收方。
/// 对应 Info.plist 里的 NSServices：NSMessage = saveText / saveURL / saveImage。
final class ServicesProvider: NSObject {
    static let shared = ServicesProvider()

    @objc func saveText(
        _ pboard: NSPasteboard,
        userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        guard let text = pboard.string(forType: .string)?.trimmedNonEmpty else { return }
        // 服务转发过来的剪贴板若带 HTML/RTF，一并保存以保留排版
        var html = pboard.string(forType: .html)?.trimmedNonEmpty
        if html == nil, let rtf = pboard.data(forType: .rtf) {
            html = RichTextRenderer.html(fromRTF: rtf)?.trimmedNonEmpty
        }
        let source = PageContext.current()
        deliver { state in
            state.captureText(text, html: html, source: source)
        }
    }

    @objc func saveURL(
        _ pboard: NSPasteboard,
        userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let urlNameType = NSPasteboard.PasteboardType("public.url-name")
        guard let raw = (pboard.string(forType: .URL) ?? pboard.string(forType: .string))?.trimmedNonEmpty,
              (try? ItemStore.normalizeURL(raw)) != nil else { return }
        let title = pboard.string(forType: urlNameType)?.trimmedNonEmpty
        let source = PageContext.current()
        deliver { state in
            state.captureURL(raw, title: title, source: source)
        }
    }

    @objc func saveImage(
        _ pboard: NSPasteboard,
        userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let jpegType = NSPasteboard.PasteboardType("public.jpeg")
        guard let data = pboard.data(forType: .png) ?? pboard.data(forType: .tiff) ?? pboard.data(forType: jpegType) else {
            return
        }
        let urlNameType = NSPasteboard.PasteboardType("public.url-name")
        let caption = pboard.string(forType: urlNameType)?.trimmedNonEmpty ?? ""
        let source = PageContext.current()
        deliver { state in
            state.captureImage(data: data, caption: caption, source: source)
        }
    }

    private func deliver(_ action: @escaping @MainActor (AppState) -> Void) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                action(AppState.shared)
            }
        }
    }
}
