import SwiftUI
import ClipNestCore

/// 顶部横向分类 tab：全部 / 文案 / 图片 / 网址，带数量。
struct FilterTabBar: View {
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(spacing: 4) {
            tab(
                title: "全部",
                symbol: "tray.full",
                count: state.counts.all,
                isSelected: state.filter == nil
            ) { state.setFilter(nil) }

            ForEach(ItemType.allCases) { type in
                tab(
                    title: type.title,
                    symbol: type.symbolName,
                    count: state.counts[type],
                    isSelected: state.filter == type
                ) { state.setFilter(type) }
            }

            Spacer(minLength: 8)

            if state.isSearching {
                HStack(spacing: 4) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10, weight: .medium))
                    Text("搜索：\(state.searchText)")
                        .font(.system(size: 11))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.primary.opacity(0.05), in: Capsule())
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.bar)
    }

    private func tab(
        title: String,
        symbol: String,
        count: Int,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .medium))
                Text(title)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                Text("\(count)")
                    .font(.system(size: 10).monospacedDigit())
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        isSelected ? Color.accentColor.opacity(0.20) : Color.primary.opacity(0.07),
                        in: Capsule()
                    )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                isSelected ? Color.accentColor.opacity(0.14) : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("只看\(title)")
    }
}
