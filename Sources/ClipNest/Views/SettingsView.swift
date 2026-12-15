import SwiftUI
import ClipNestCore

struct SettingsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        Form {
            Section("全局悬浮按钮") {
                Toggle(
                    "显示全局悬浮按钮",
                    isOn: Binding(
                        get: { state.floatingButtonVisible },
                        set: { state.setFloatingButtonVisible($0) }
                    )
                )
                Text("关闭后悬浮按钮立即隐藏，收藏仍可用 \(state.captureSelectionHotKey.displayText) / \(state.saveClipboardHotKey.displayText)、右键服务、拖到主窗口或菜单栏。开启时按钮置顶在所有窗口之上，可按住拖动位置（位置会记住），点击打开主窗口，右键可隐藏。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Section("快捷键") {
                HotKeyRecorderRow(
                    title: "抓取选中内容（无选中时存当前页网址）",
                    config: state.captureSelectionHotKey,
                    isDefault: state.captureSelectionHotKey == HotKeyKind.captureSelection.defaultConfig,
                    onSet: { state.setHotKey(.captureSelection, to: $0) },
                    onReset: { _ = state.resetHotKey(.captureSelection) }
                )
                HotKeyRecorderRow(
                    title: "保存剪贴板内容",
                    config: state.saveClipboardHotKey,
                    isDefault: state.saveClipboardHotKey == HotKeyKind.saveClipboard.defaultConfig,
                    onSet: { state.setHotKey(.saveClipboard, to: $0) },
                    onReset: { _ = state.resetHotKey(.saveClipboard) }
                )
                Text("点一下快捷键按钮后按下新组合键（需包含 ⌘ / ⌥ / ⌃ 之一，Esc 取消）。抓取选中内容需要辅助功能权限；全局热键会占用该组合键的系统输入。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Section("其他入口") {
                LabeledContent("右键 ▸ 服务", value: "Safari：选中文字 / 图片后右键 ▸ 服务 ▸ 收藏到 随手+")
                LabeledContent("拖拽", value: "图片、链接、文字拖进主窗口或悬浮按钮")
            }
            Section("辅助功能权限") {
                HStack {
                    Label(
                        state.accessibilityTrusted ? "已授权" : "未授权",
                        systemImage: state.accessibilityTrusted ? "checkmark.circle.fill" : "xmark.circle.fill"
                    )
                    .foregroundStyle(state.accessibilityTrusted ? Color.green : Color.orange)
                    Spacer()
                    if !state.accessibilityTrusted {
                        Button("请求授权") { SelectionReader.requestAccessibility() }
                        Button("打开系统设置") { SelectionReader.openAccessibilitySettings() }
                    }
                }
                Text("仅用于读取前台 App 的选中文本与页面地址；随手+ 不保存也不会外传任何内容。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Section("数据") {
                LabeledContent("存储位置") {
                    HStack(spacing: 8) {
                        Text(state.store.directory.path)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Button("在 Finder 中显示") { state.openDataDirectory() }
                    }
                }
                LabeledContent(
                    "统计",
                    value: "共 \(state.counts.all) 条（文案 \(state.counts.text) · 图片 \(state.counts.image) · 网址 \(state.counts.url)）"
                )
                LabeledContent("范围", value: "全部数据只保存在本机，无网络请求")
            }
        }
        .formStyle(.grouped)
        .tint(Brand.coral)
        .toastOverlay()
        .frame(width: 580)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { state.refreshAccessibility() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.refreshAccessibility()
        }
    }
}
