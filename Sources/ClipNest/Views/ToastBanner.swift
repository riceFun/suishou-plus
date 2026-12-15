import SwiftUI

/// 全局提示条：居中、大字号、主题配色（错误=珊瑚渐变白字，成功=暖米色墨字），确保看得清。
struct ToastBanner: View {
    let message: String

    private var isError: Bool {
        let keywords = ["失败", "错误", "不能", "无效", "冲突", "占用", "锁", "不可用", "未保存", "已被", "无法"]
        return keywords.contains { message.contains($0) }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 19, weight: .semibold))
            Text(message)
                .font(.system(size: 15, weight: .semibold))
                .multilineTextAlignment(.leading)
                .lineLimit(5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(isError ? Color.white : Color(red: 0.078, green: 0.149, blue: 0.184))
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background {
            background
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isError ? Color.white.opacity(0.35) : Brand.coral.opacity(0.45), lineWidth: 1.5)
        )
        .shadow(color: .black.opacity(0.30), radius: 20, y: 8)
        .frame(maxWidth: 460)
        .padding(.horizontal, 32)
    }

    @ViewBuilder
    private var background: some View {
        if isError {
            LinearGradient(
                colors: [
                    Color(red: 0.965, green: 0.380, blue: 0.220),
                    Color(red: 0.855, green: 0.235, blue: 0.105),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            LinearGradient(
                colors: [Brand.creamLight, Brand.creamDark],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

/// 把当前 AppState.toast 以居中主题 Toast 叠在任意窗口上（主窗口与设置窗口共用）
private struct ToastOverlayModifier: ViewModifier {
    @Environment(AppState.self) private var state

    func body(content: Content) -> some View {
        content
            .overlay {
                if let toast = state.toast {
                    ToastBanner(message: toast)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.82), value: state.toast)
    }
}

extension View {
    func toastOverlay() -> some View {
        modifier(ToastOverlayModifier())
    }
}
