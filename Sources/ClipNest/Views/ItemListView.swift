import SwiftUI
import ClipNestCore

struct ItemListView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        Group {
            if state.items.isEmpty {
                EmptyListView()
            } else {
                List(selection: $state.selectedID) {
                    ForEach(state.items) { item in
                        ItemRow(item: item)
                            .tag(item.id)
                            .contextMenu { ItemContextMenu(item: item) }
                    }
                }
                .listStyle(.inset)
                .onDeleteCommand { state.deleteSelected() }
            }
        }
    }
}

struct ItemRow: View {
    @Environment(AppState.self) private var state
    let item: Item

    var body: some View {
        HStack(spacing: 10) {
            thumbnail
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayTitle)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Text(item.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                Text(item.type.title)
                    .font(.system(size: 10, weight: .medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(typeColor.opacity(0.14), in: Capsule())
                    .foregroundStyle(typeColor)
                Text(item.timeText)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var thumbnail: some View {
        if item.type == .image, let image = state.store.thumbnail(for: item, maxPixel: 120) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                typeColor.opacity(0.12)
                Image(systemName: item.type.symbolName)
                    .font(.system(size: 16))
                    .foregroundStyle(typeColor)
            }
        }
    }

    private var typeColor: Color {
        switch item.type {
        case .text: return .blue
        case .image: return .purple
        case .url: return .teal
        }
    }
}

struct ItemContextMenu: View {
    @Environment(AppState.self) private var state
    let item: Item

    var body: some View {
        switch item.type {
        case .text:
            Button("复制文案") { state.copy(item) }
        case .image:
            Button("复制图片") { state.copy(item) }
            Button("在 Finder 中显示") { state.reveal(item) }
        case .url:
            Button("打开链接") { state.openURL(item.url) }
            Button("复制链接") { state.copy(item) }
        }
        if let sourceURL = item.sourceURL {
            Button("打开来源页面") { state.openURL(sourceURL) }
        }
        Divider()
        Button("删除", role: .destructive) { state.delete(item) }
    }
}

struct EmptyListView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.system(size: 14, weight: .medium))
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var icon: String {
        if state.isSearching { return "magnifyingglass" }
        switch state.filter {
        case .none: return "tray"
        case .text: return "text.quote"
        case .image: return "photo"
        case .url: return "link"
        }
    }

    private var title: String {
        if state.isSearching { return "没有匹配「\(state.searchText)」的收藏" }
        if let filter = state.filter { return "还没有收藏\(filter.title)" }
        return "还没有收藏内容"
    }

    private var message: String {
        if state.isSearching { return "换个关键词试试，搜索范围包含正文、网址与来源。" }
        switch state.filter {
        case .text: return "选中文字后按 ⌥⌘S，或复制后按 ⌥⌘V。"
        case .image: return "复制图片后按 ⌥⌘V，或在 Safari 图片右键 ▸ 服务 ▸ 收藏到 ClipNest。"
        case .url: return "复制网址后按 ⌥⌘V，或点一下页面再按 ⌥⌘S 保存当前页。"
        case .none: return "网页里右键 ▸ 服务 ▸ 收藏到 ClipNest；\n或者选中文字后按 ⌥⌘S、复制后按 ⌥⌘V。"
        }
    }
}
