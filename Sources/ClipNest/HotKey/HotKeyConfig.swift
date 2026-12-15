import AppKit
import Carbon.HIToolbox

enum HotKeyKind: String, Codable, Sendable {
    case captureSelection
    case saveClipboard

    var defaultConfig: HotKeyConfig {
        switch self {
        case .captureSelection:
            return HotKeyConfig(keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(optionKey))
        case .saveClipboard:
            return HotKeyConfig(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(optionKey))
        }
    }

    var title: String {
        switch self {
        case .captureSelection: return "抓取选中内容（无选中时存当前页网址）"
        case .saveClipboard: return "保存剪贴板内容"
        }
    }

    var defaultsKey: String { "hotkey.\(rawValue)" }
}

/// 一个全局热键：Carbon 键码 + Carbon 修饰键掩码。
struct HotKeyConfig: Codable, Equatable, Hashable, Sendable {
    var keyCode: UInt32
    var modifiers: UInt32

    /// 至少包含 ⌘ / ⌥ / ⌃ 之一，且不能是 Esc
    var isValid: Bool {
        let required = UInt32(cmdKey | optionKey | controlKey)
        guard modifiers & required != 0 else { return false }
        guard keyCode != UInt32(kVK_Escape) else { return false }
        return true
    }

    /// 展示用，如 "⌥S"、"⌃⌥Space"
    var displayText: String {
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        text += HotKeyConfig.keyName(for: keyCode)
        return text
    }

    static func from(event: NSEvent) -> HotKeyConfig {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        return HotKeyConfig(keyCode: UInt32(event.keyCode), modifiers: carbon)
    }

    static func keyName(for keyCode: UInt32) -> String {
        if let name = specialKeyNames[Int(keyCode)] { return name }
        if let name = ansiKeyNames[Int(keyCode)] { return name }
        return "键\(keyCode)"
    }

    private static let specialKeyNames: [Int: String] = [
        kVK_Space: "Space",
        kVK_Return: "↩",
        kVK_Tab: "⇥",
        kVK_Delete: "⌫",
        kVK_ForwardDelete: "⌦",
        kVK_LeftArrow: "←",
        kVK_RightArrow: "→",
        kVK_UpArrow: "↑",
        kVK_DownArrow: "↓",
        kVK_Home: "↖",
        kVK_End: "↘",
        kVK_PageUp: "⇞",
        kVK_PageDown: "⇟",
        kVK_F1: "F1",
        kVK_F2: "F2",
        kVK_F3: "F3",
        kVK_F4: "F4",
        kVK_F5: "F5",
        kVK_F6: "F6",
        kVK_F7: "F7",
        kVK_F8: "F8",
        kVK_F9: "F9",
        kVK_F10: "F10",
        kVK_F11: "F11",
        kVK_F12: "F12",
        kVK_ANSI_KeypadEnter: "⌤",
        kVK_ANSI_KeypadPlus: "＋",
        kVK_ANSI_KeypadMinus: "－",
        kVK_ANSI_KeypadMultiply: "＊",
        kVK_ANSI_KeypadDivide: "／",
    ]

    private static let ansiKeyNames: [Int: String] = [
        kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D", kVK_ANSI_E: "E",
        kVK_ANSI_F: "F", kVK_ANSI_G: "G", kVK_ANSI_H: "H", kVK_ANSI_I: "I", kVK_ANSI_J: "J",
        kVK_ANSI_K: "K", kVK_ANSI_L: "L", kVK_ANSI_M: "M", kVK_ANSI_N: "N", kVK_ANSI_O: "O",
        kVK_ANSI_P: "P", kVK_ANSI_Q: "Q", kVK_ANSI_R: "R", kVK_ANSI_S: "S", kVK_ANSI_T: "T",
        kVK_ANSI_U: "U", kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X", kVK_ANSI_Y: "Y",
        kVK_ANSI_Z: "Z",
        kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3", kVK_ANSI_4: "4",
        kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7", kVK_ANSI_8: "8", kVK_ANSI_9: "9",
        kVK_ANSI_Minus: "-", kVK_ANSI_Equal: "=",
        kVK_ANSI_LeftBracket: "[", kVK_ANSI_RightBracket: "]",
        kVK_ANSI_Backslash: "\\", kVK_ANSI_Semicolon: ";", kVK_ANSI_Quote: "'",
        kVK_ANSI_Comma: ",", kVK_ANSI_Period: ".", kVK_ANSI_Slash: "/", kVK_ANSI_Grave: "`",
    ]
}

enum HotKeyStore {
    static func load(_ kind: HotKeyKind) -> HotKeyConfig {
        guard let data = UserDefaults.standard.data(forKey: kind.defaultsKey),
              let config = try? JSONDecoder().decode(HotKeyConfig.self, from: data),
              config.isValid else {
            return kind.defaultConfig
        }
        return config
    }

    static func save(_ kind: HotKeyKind, _ config: HotKeyConfig) {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: kind.defaultsKey)
        }
    }
}
