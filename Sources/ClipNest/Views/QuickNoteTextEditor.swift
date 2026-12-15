import SwiftUI
import AppKit
import Carbon.HIToolbox

/// 速记用输入框（NSTextView）：Enter 保存、Shift+Enter 换行、Esc 取消，支持中文输入法组字。
struct QuickNoteTextEditor: NSViewRepresentable {
    @Binding var text: String
    let onSave: () -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textView = QuickNoteTextView(frame: NSRect(x: 0, y: 0, width: 260, height: 100))
        textView.delegate = context.coordinator
        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.font = NSFont.systemFont(ofSize: 13)
        textView.textColor = .labelColor
        textView.insertionPointColor = .labelColor
        textView.textContainerInset = NSSize(width: 6, height: 9)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: 0)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.string = text
        textView.onSave = onSave
        textView.onCancel = onCancel
        scrollView.documentView = textView

        DispatchQueue.main.async {
            textView.window?.makeFirstResponder(textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? QuickNoteTextView else { return }
        textView.onSave = onSave
        textView.onCancel = onCancel
        if textView.string != text, !textView.hasMarkedText() {
            textView.string = text
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: QuickNoteTextEditor

        init(_ parent: QuickNoteTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            if parent.text != textView.string {
                parent.text = textView.string
            }
        }
    }
}

final class QuickNoteTextView: NSTextView {
    var onSave: (() -> Void)?
    var onCancel: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        // 中文输入法组字中不拦截回车/Esc
        if hasMarkedText() {
            super.keyDown(with: event)
            return
        }
        let key = event.keyCode
        if key == UInt16(kVK_Escape) {
            onCancel?()
            return
        }
        if key == UInt16(kVK_Return) || key == UInt16(kVK_ANSI_KeypadEnter) {
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags.contains(.shift) {
                // Shift+Enter 换行
                super.keyDown(with: event)
            } else if flags.isEmpty || flags == .command {
                // Enter / ⌘↩ 保存
                onSave?()
            } else {
                super.keyDown(with: event)
            }
            return
        }
        super.keyDown(with: event)
    }
}
