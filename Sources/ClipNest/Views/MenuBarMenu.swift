import SwiftUI
import ClipNestCore

struct MenuBarMenu: View {
    @Environment(AppState.self) private var state
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("打开 随手+") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        Divider()
        Button("保存剪贴板内容  \(state.saveClipboardHotKey.displayText)") { state.captureClipboard() }
        Button("抓取选中内容  \(state.captureSelectionHotKey.displayText)") { state.captureSelection() }
        Button(state.floatingButtonVisible ? "隐藏悬浮按钮" : "显示悬浮按钮") {
            state.setFloatingButtonVisible(!state.floatingButtonVisible)
        }
        Divider()
        Text("共 \(state.counts.all) 条：文案 \(state.counts.text) · 图片 \(state.counts.image) · 网址 \(state.counts.url)")
        Divider()
        if !state.accessibilityTrusted {
            Button("授予辅助功能权限…") {
                SelectionReader.requestAccessibility()
                SelectionReader.openAccessibilitySettings()
            }
            Divider()
        }
        Button("设置…") { openSettings() }
        Button("退出 随手+") { NSApp.terminate(nil) }
    }
}
