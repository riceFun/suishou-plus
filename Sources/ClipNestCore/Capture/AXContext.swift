import AppKit
import ApplicationServices

public struct AXContextSnapshot: Sendable {
    public var text: String?
    public var pageURL: String?
    public var pageTitle: String?
    public var appName: String?
}

/// 通过 Accessibility API 读取前台 App 的选中文本与当前网页信息。
/// 未授权辅助功能时所有读取都会失败并返回空结果。
public enum AXContext {
    public static func read() -> AXContextSnapshot {
        let app = NSWorkspace.shared.frontmostApplication
        var snapshot = AXContextSnapshot(
            text: nil,
            pageURL: nil,
            pageTitle: nil,
            appName: app?.localizedName
        )
        guard let pid = app?.processIdentifier else { return snapshot }
        let appElement = AXUIElementCreateApplication(pid)

        let focused = element(appElement, kAXFocusedUIElementAttribute)
        let window = element(appElement, kAXFocusedWindowAttribute)

        if let focused {
            snapshot.text = string(focused, kAXSelectedTextAttribute)?.trimmedNonEmpty
            if let web = ancestorWebArea(of: focused) {
                snapshot.pageURL = urlString(web, kAXURLAttribute) ?? urlString(web, kAXDocumentAttribute)
                snapshot.pageTitle = string(web, kAXTitleAttribute)?.trimmedNonEmpty
            }
        }

        if snapshot.pageURL == nil, let window {
            snapshot.pageURL = webAreaURL(in: window)
        }
        if snapshot.pageURL == nil, let window {
            snapshot.pageURL = addressBarURL(in: window)
        }
        if snapshot.pageTitle == nil, let window {
            snapshot.pageTitle = string(window, kAXTitleAttribute)?.trimmedNonEmpty
        }
        return snapshot
    }

    // MARK: - AX 基础操作

    static func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var out: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &out)
        return result == .success ? out : nil
    }

    static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        guard let value = value(element, attribute) else { return nil }
        return value as? String
    }

    static func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = value(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return (value as! AXUIElement)
    }

    static func urlString(_ element: AXUIElement, _ attribute: String) -> String? {
        guard let value = value(element, attribute) else { return nil }
        if let text = value as? String, !text.isEmpty { return text }
        if let url = value as? URL { return url.absoluteString }
        return nil
    }

    // MARK: - 定位网页区域

    static func ancestorWebArea(of element: AXUIElement) -> AXUIElement? {
        var current: AXUIElement? = element
        var depth = 0
        while let node = current, depth < 40 {
            if string(node, kAXRoleAttribute) == "AXWebArea" { return node }
            current = self.element(node, kAXParentAttribute)
            depth += 1
        }
        return nil
    }

    /// 从窗口向下做有界 BFS 查找 AXWebArea。
    /// Chrome 的 AXWebArea 有时不暴露 URL，退而读取地址栏输入框的值。
    static func addressBarURL(in root: AXUIElement) -> String? {
        var queue: [(AXUIElement, Int)] = [(root, 0)]
        var visited = 0
        var fallback: String?
        while !queue.isEmpty, visited < 400 {
            let (node, depth) = queue.removeFirst()
            visited += 1
            if string(node, kAXRoleAttribute) == "AXTextField",
               let raw = string(node, kAXValueAttribute)?.trimmedNonEmpty,
               let url = PasteboardReader.validWebURL(raw)?.absoluteString {
                let identifier = (string(node, kAXIdentifierAttribute) ?? "").lowercased()
                let description = (string(node, kAXDescriptionAttribute) ?? "").lowercased()
                if identifier.contains("address") || description.contains("address") || description.contains("地址") {
                    return url
                }
                if fallback == nil, depth <= 4 {
                    fallback = url
                }
            }
            if depth < 5, let children = value(node, kAXChildrenAttribute) as? [AXUIElement] {
                for child in children {
                    queue.append((child, depth + 1))
                }
            }
        }
        return fallback
    }

    /// 从窗口向下做有界 BFS 查找 AXWebArea。
    static func webAreaURL(in root: AXUIElement) -> String? {
        var queue: [(AXUIElement, Int)] = [(root, 0)]
        var visited = 0
        while !queue.isEmpty, visited < 600 {
            let (node, depth) = queue.removeFirst()
            visited += 1
            if string(node, kAXRoleAttribute) == "AXWebArea" {
                if let url = urlString(node, kAXURLAttribute) ?? urlString(node, kAXDocumentAttribute) {
                    return url
                }
            }
            if depth < 8, let children = value(node, kAXChildrenAttribute) as? [AXUIElement] {
                for child in children {
                    queue.append((child, depth + 1))
                }
            }
        }
        return nil
    }
}
