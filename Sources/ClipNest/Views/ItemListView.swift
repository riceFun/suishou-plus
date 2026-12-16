import SwiftUI
import ClipNestCore

struct ItemListView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        Group {
            if state.items.isEmpty {
                EmptyListView()
            } else if state.groupByDate {
                List {
                    ForEach(state.groupedItems) { group in
                        Section {
                            ForEach(group.items) { item in
                                row(for: item)
                            }
                        } header: {
                            DayHeaderView(day: group.day, count: group.items.count, todayStart: state.todayStart)
                        }
                    }
                }
                .listStyle(.inset)
                .onDeleteCommand { state.deleteSelected() }
            } else {
                List {
                    ForEach(state.items) { item in
                        row(for: item)
                    }
                }
                .listStyle(.inset)
                .onDeleteCommand { state.deleteSelected() }
            }
        }
    }

    /// 自绘选中态（品牌珊瑚色），避免系统蓝色高亮与主题不一致
    private func row(for item: Item) -> some View {
        let selected = state.selectedID == item.id
        return ItemRow(item: item)
            .listRowBackground(
                RoundedRectangle(cornerRadius: 6)
                    .fill(selected ? Brand.coral.opacity(0.14) : Color.clear)
                    .padding(.vertical, 1)
                    .padding(.horizontal, 2)
            )
            .contextMenu { ItemContextMenu(item: item) }
    }
}

/// 日期分组组头：今天/昨天 · yyyy/MM/dd 周X，右侧显示条数
struct DayHeaderView: View {
    let day: Date
    let count: Int
    /// 由 AppState 提供的「今天零点」，随时间变化触发组头重新计算
    let todayStart: Date

    var body: some View {
        HStack(spacing: 6) {
            Text(Self.title(for: day, todayStart: todayStart))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Text("\(count) 条")
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }

    static func title(for day: Date, todayStart: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy/MM/dd EEE"
        let base = formatter.string(from: day)
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day)
        if dayStart == todayStart { return "今天 · \(base)" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart), dayStart == yesterday {
            return "昨天 · \(base)"
        }
        return base
    }
}

struct ItemRow: View {
    @Environment(AppState.self) private var state
    let item: Item
    @State private var isHoveringRow = false

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                thumbnail
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.displayTitle)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    Text(subtitleLine)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
            }
            .contentShape(Rectangle())
            .onTapGesture { state.selectedID = item.id }

            if item.isLocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary.opacity(0.65))
                    .help("已锁定")
            }
            deleteButton
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
        .onHover { isHoveringRow = $0 }
    }

    /// 类型 · 保存时间 · 摘要（时间放前面，窄列下时间不被截掉）
    private var subtitleLine: String {
        "\(item.type.title) · \(item.timeText) · \(item.subtitle)"
    }

    /// 行内快捷删除按钮（悬停高亮为红色）
    private var deleteButton: some View {
        Button {
            state.delete(item)
        } label: {
            Image(systemName: "trash")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(deleteForeground)
                .frame(width: 24, height: 24)
                .background(deleteBackground, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(item.isLocked ? "已锁定，请先解锁后删除" : "删除这条收藏")
        .accessibilityLabel("删除")
    }

    /// 锁定状态下删除按钮置灰（仍可点击，点击后提示先解锁）
    private var deleteForeground: Color {
        if item.isLocked { return Color.secondary.opacity(0.35) }
        return isHoveringRow ? Color.red : Color.secondary.opacity(0.65)
    }

    private var deleteBackground: Color {
        if item.isLocked { return Color.clear }
        return isHoveringRow ? Color.red.opacity(0.10) : Color.clear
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
        case .text: return Brand.coral
        case .image: return Brand.teal
        case .url: return Brand.ink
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
        let select = state.captureSelectionHotKey.displayText
        let clipboard = state.saveClipboardHotKey.displayText
        switch state.filter {
        case .text: return "选中文字后按 \(select)，或复制后按 \(clipboard)。"
        case .image: return "复制图片后按 \(clipboard)，或在 Safari 图片右键 ▸ 服务 ▸ 收藏到 随手+。"
        case .url: return "复制网址后按 \(clipboard)，或点一下页面再按 \(select) 保存当前页。"
        case .none: return "网页里右键 ▸ 服务 ▸ 收藏到 随手+；\n或选中后按 \(select)、复制后按 \(clipboard)；\n临时想法点上方「＋ 速记一条想法」直接记。"
        }
    }
}
