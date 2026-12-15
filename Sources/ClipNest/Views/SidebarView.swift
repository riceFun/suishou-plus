import SwiftUI
import ClipNestCore

struct SidebarView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        List {
            Section("收藏") {
                row(
                    title: "全部",
                    symbol: "tray.full",
                    count: state.counts.all,
                    isSelected: state.filter == nil
                ) { state.setFilter(nil) }

                ForEach(ItemType.allCases) { type in
                    row(
                        title: type.title,
                        symbol: type.symbolName,
                        count: state.counts[type],
                        isSelected: state.filter == type
                    ) { state.setFilter(type) }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9))
                Text("数据仅保存在本机")
                    .font(.system(size: 11))
                Spacer()
            }
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
    }

    private func row(
        title: String,
        symbol: String,
        count: Int,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 13))
                Spacer(minLength: 4)
                Text("\(count)")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .background(
                isSelected ? Color.accentColor.opacity(0.16) : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 2, leading: 6, bottom: 2, trailing: 6))
    }
}
