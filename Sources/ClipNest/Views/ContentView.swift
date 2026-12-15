import SwiftUI
import UniformTypeIdentifiers
import ClipNestCore

struct ContentView: View {
    @Environment(AppState.self) private var state
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow
    @State private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            if !state.accessibilityTrusted {
                permissionBanner
                Divider()
            }
            FilterTabBar()
            Divider()
            HSplitView {
                listColumn
                    .frame(minWidth: 280, idealWidth: 340, maxWidth: 420, maxHeight: .infinity)
                DetailView()
                    .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay(alignment: .bottom) {
            if let toast = state.toast {
                Text(toast)
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                    .shadow(color: .black.opacity(0.16), radius: 8, y: 2)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: state.toast)
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                    .padding(6)
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.image, .url, .plainText, .fileURL], isTargeted: $isDropTargeted) { providers in
            DropCapture.handle(providers: providers, state: state)
            return true
        }
        .tint(Brand.coral)
        .background(WindowAccessor())
        .onAppear {
            let open = openWindow
            AppDelegate.shared?.openMainAction = { open(id: "main") }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.refreshAccessibility()
        }
        .toolbar { toolbarContent }
    }

    // MARK: - 左列：搜索 + 列表

    private var listColumn: some View {
        VStack(spacing: 0) {
            searchRow
            QuickNoteComposer()
            Divider()
            ItemListView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 搜索框 + 右侧排序按钮（按日期分组）
    private var searchRow: some View {
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                TextField(
                    "搜索文案、网址、来源",
                    text: Binding(
                        get: { state.searchText },
                        set: { newValue in
                            guard state.searchText != newValue else { return }
                            state.searchText = newValue
                            state.reload()
                        }
                    )
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                if !state.searchText.isEmpty {
                    Button {
                        state.searchText = ""
                        state.reload()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .help("清空搜索")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))

            sortButton
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    /// 排序按钮：开启后按自然日分组（组头显示日期，由近到远），组内再按时间由近到远
    private var sortButton: some View {
        Button {
            state.toggleGroupByDate()
        } label: {
            Image(systemName: state.groupByDate ? "calendar" : "arrow.up.arrow.down")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(state.groupByDate ? Brand.coral : Color.secondary)
                .frame(width: 28, height: 28)
                .background(
                    state.groupByDate ? Brand.coral.opacity(0.14) : Color.primary.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 7)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(state.groupByDate ? "已按日期分组（由近到远），点击切回普通排序" : "按日期分组排序：同一日期归为一组，组头显示日期，由近到远")
        .accessibilityLabel(state.groupByDate ? "关闭按日期分组" : "按日期分组排序")
    }

    // MARK: - 工具栏

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                state.captureClipboard()
            } label: {
                Label("保存剪贴板（\(state.saveClipboardHotKey.displayText)）", systemImage: "doc.on.clipboard")
            }
            .help("保存剪贴板当前内容（\(state.saveClipboardHotKey.displayText)）")

            Button {
                state.captureSelection()
            } label: {
                Label("抓取选中内容（\(state.captureSelectionHotKey.displayText)）", systemImage: "text.cursor")
            }
            .help("抓取当前选中的文案；没有选中时保存当前页网址（\(state.captureSelectionHotKey.displayText)）")

            Button {
                NSApp.activate(ignoringOtherApps: true)
                openSettings()
            } label: {
                Label("设置", systemImage: "gearshape")
            }
            .help("设置：全局悬浮按钮开关、快捷键、权限、数据位置（⌘,）")
        }
    }

    // MARK: - 权限提示

    private var permissionBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text("\(state.captureSelectionHotKey.displayText) 抓取其他 App 的选中内容需要辅助功能权限；未授权时可用 \(state.saveClipboardHotKey.displayText) 保存剪贴板，或在 Safari 右键 ▸ 服务 ▸ 收藏到 随手+。")
                .font(.system(size: 12))
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("去授权") {
                SelectionReader.requestAccessibility()
                SelectionReader.openAccessibilitySettings()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color.orange.opacity(0.10))
    }
}
