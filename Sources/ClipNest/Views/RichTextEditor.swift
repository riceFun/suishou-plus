import SwiftUI
import AppKit
import ClipNestCore

/// 可编辑的富文本视图（NSTextView）：用于在详情页里继续编辑已收藏的文案。
/// 实时把内容变化回调出去（由 DetailView 做防抖自动保存）。
struct RichTextEditor: NSViewRepresentable {
    let attributed: NSAttributedString
    let onChange: (NSAttributedString) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onChange: onChange)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 480))
        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = true
        textView.allowsUndo = true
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
        context.coordinator.applied = attributed
        scrollView.documentView = textView

        DispatchQueue.main.async {
            textView.window?.makeFirstResponder(textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.onChange = onChange
        guard let textView = scrollView.documentView as? NSTextView else { return }
        // 只有外部传入的内容确实换了一份（例如切换条目）才覆盖，避免输入时重置光标
        if !(context.coordinator.applied?.isEqual(to: attributed) ?? false) {
            context.coordinator.applied = attributed
            textView.textStorage?.setAttributedString(attributed)
            textView.undoManager?.removeAllActions()
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var onChange: (NSAttributedString) -> Void
        var applied: NSAttributedString?

        init(onChange: @escaping (NSAttributedString) -> Void) {
            self.onChange = onChange
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView,
                  let storage = textView.textStorage else { return }
            onChange(NSAttributedString(attributedString: storage))
        }
    }
}
