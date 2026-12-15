import SwiftUI
import ClipNestCore

struct SettingsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        Form {
            Section("快捷入口") {
                LabeledContent("⌥⌘S", value: "抓取当前选中内容；无选中时保存当前页网址")
                LabeledContent("⌥⌘V", value: "保存剪贴板当前内容")
                LabeledContent("右键 ▸ 服务", value: "Safari：选中文字 / 图片后右键 ▸ 服务 ▸ 收藏到 ClipNest")
                LabeledContent("拖拽", value: "图片、链接、文字拖进主窗口")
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
                Text("仅用于读取前台 App 的选中文本与页面地址；ClipNest 不保存也不会外传任何内容。")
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
        .frame(width: 580)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { state.refreshAccessibility() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.refreshAccessibility()
        }
    }
}
