import SwiftUI
import UniformTypeIdentifiers
import ClipNestCore

struct ContentView: View {
    @Environment(AppState.self) private var state
    @State private var isDropTargeted = false

    var body: some View {
        @Bindable var state = state
        VStack(spacing: 0) {
            if !state.accessibilityTrusted {
                permissionBanner
                Divider()
            }
            NavigationSplitView {
                SidebarView()
                    .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 240)
            } content: {
                ItemListView()
                    .navigationSplitViewColumnWidth(min: 300, ideal: 360, max: 480)
                    .searchable(text: $state.searchText, placement: .toolbar, prompt: "搜索文案、网址、来源")
            } detail: {
                DetailView()
            }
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
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            state.refreshAccessibility()
        }
        .toolbar { toolbarContent }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                state.captureClipboard()
            } label: {
                Label("保存剪贴板（⌥⌘V）", systemImage: "doc.on.clipboard")
            }
            .help("保存剪贴板当前内容（⌥⌘V）")

            Button {
                state.captureSelection()
            } label: {
                Label("抓取选中内容（⌥⌘S）", systemImage: "text.cursor")
            }
            .help("抓取当前选中的文案；没有选中时保存当前页网址（⌥⌘S）")
        }
    }

    private var permissionBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text("⌥⌘S 抓取其他 App 的选中内容需要辅助功能权限；未授权时可用 ⌥⌘V 保存剪贴板，或在 Safari 右键 ▸ 服务 ▸ 收藏到 ClipNest。")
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
