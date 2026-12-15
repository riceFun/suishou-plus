import SwiftUI
import AppKit
import ClipNestCore

/// 只读富文本预览（NSTextView）：支持选择复制与点击链接。
/// 不走 WebKit，不会加载任何远程资源。
struct RichTextPreview: NSViewRepresentable {
    let attributed: NSAttributedString
    let onOpenURL: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onOpenURL: onOpenURL)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 480))
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = true
        textView.drawsBackground = false
        textView.usesFontPanel = false
        textView.textContainerInset = NSSize(width: 24, height: 20)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: 0)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.delegate = context.coordinator
        textView.linkTextAttributes = [.foregroundColor: RichTextRenderer.linkColor]
        textView.textStorage?.setAttributedString(attributed)
        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.onOpenURL = onOpenURL
        guard let textView = scrollView.documentView as? NSTextView else { return }
        if !(textView.textStorage?.isEqual(to: attributed) ?? false) {
            textView.textStorage?.setAttributedString(attributed)
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var onOpenURL: (URL) -> Void

        init(onOpenURL: @escaping (URL) -> Void) {
            self.onOpenURL = onOpenURL
        }

        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            if let url = link as? URL {
                onOpenURL(url)
                return true
            }
            if let string = link as? String, let url = URL(string: string) {
                onOpenURL(url)
                return true
            }
            return false
        }
    }
}
