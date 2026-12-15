import AppKit
import Carbon.HIToolbox

/// 抓取当前选中内容：先用 AX 直接读取，读不到时模拟 ⌘C 并恢复原剪贴板。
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

    public static func capture() -> AXContextSnapshot {
        var snapshot = AXContext.read()
        if snapshot.text == nil, isAccessibilityTrusted {
            snapshot.text = simulateCopyText()
        }
        return snapshot
    }

    /// 模拟一次 ⌘C，读取新复制的文本后把剪贴板恢复为原内容。
    static func simulateCopyText() -> String? {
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

        let deadline = Date().addingTimeInterval(0.5)
        while pasteboard.changeCount == before && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.02))
        }

        guard pasteboard.changeCount != before else { return nil }
        let text = pasteboard.string(forType: .string)?.trimmedNonEmpty
        snapshot.restore(to: pasteboard)
        return text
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
