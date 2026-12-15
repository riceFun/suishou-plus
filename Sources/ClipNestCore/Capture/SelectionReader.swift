import AppKit
import Carbon.HIToolbox

public struct SelectionCapture {
    public var snapshot: AXContextSnapshot
    /// 模拟 ⌘C 得到的完整剪贴板内容（文本可能带 HTML 富文本）；没有可复制内容时为 nil
    public var payload: PasteboardPayload?

    public init(snapshot: AXContextSnapshot, payload: PasteboardPayload?) {
        self.snapshot = snapshot
        self.payload = payload
    }
}

/// 抓取当前选中内容：先用 AX 读取页面上下文，再模拟 ⌘C 拿完整内容（含富文本），
/// 读完把剪贴板恢复原样。没有可复制内容时退回 AX 选中文本 / 当前页网址。
public enum SelectionReader {
    public static var isAccessibilityTrusted: Bool {
        AXIsProcessTrusted()
    }

    /// 弹出系统授权引导（异步，不阻塞）。
    public static func requestAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    public static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    public static func capture() -> SelectionCapture {
        let snapshot = AXContext.read()
        guard isAccessibilityTrusted else {
            return SelectionCapture(snapshot: snapshot, payload: nil)
        }
        let payload = simulateCopyPayload()
        return SelectionCapture(snapshot: snapshot, payload: payload)
    }

    /// 模拟一次 ⌘C，读取新复制的完整内容（文本/图片/链接，文本可带 HTML），再把剪贴板恢复为原内容。
    static func simulateCopyPayload() -> PasteboardPayload? {
        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot(pasteboard)
        let before = pasteboard.changeCount

        guard let source = CGEventSource(stateID: .combinedSessionState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: false) else {
            return nil
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)

        let deadline = Date().addingTimeInterval(0.35)
        while pasteboard.changeCount == before && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.02))
        }

        guard pasteboard.changeCount != before else { return nil }
        let payload = PasteboardReader.read(from: pasteboard)
        snapshot.restore(to: pasteboard)
        return payload
    }
}

/// 剪贴板内容快照，用于在模拟复制后恢复。
struct PasteboardSnapshot {
    private let items: [[NSPasteboard.PasteboardType: Data]]

    init(_ pasteboard: NSPasteboard) {
        items = (pasteboard.pasteboardItems ?? []).map { item in
            var dict: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    dict[type] = data
                }
            }
            return dict
        }
    }

    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }
        let restored: [NSPasteboardItem] = items.map { dict in
            let item = NSPasteboardItem()
            for (type, data) in dict {
                item.setData(data, forType: type)
            }
            return item
        }
        pasteboard.writeObjects(restored)
    }
}
