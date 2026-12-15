import SwiftUI
import ClipNestCore

/// 搜索框下方的「＋ 速记一条想法」：展开成小编辑器，保存为一条文案收藏（来源记为「速记」）。
struct QuickNoteComposer: View {
    @Environment(AppState.self) private var state
    @State private var isExpanded = false
    @State private var draft = ""
    @State private var handledRequest = 0
    @State private var editorFocused = false

    var body: some View {
        VStack(spacing: 0) {
            if isExpanded {
                composer
            } else {
                entryButton
            }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
        .onAppear {
            // 窗口是收到请求之后才创建的（如双击悬浮按钮重新打开主窗口）也能补上
            if state.quickNoteRequest > handledRequest {
                handledRequest = state.quickNoteRequest
                expand()
            }
        }
        .onChange(of: state.quickNoteRequest) { _, newValue in
            guard newValue > handledRequest else { return }
            handledRequest = newValue
            expand()
        }
    }

    private func expand() {
        withAnimation(.easeOut(duration: 0.16)) { isExpanded = true }
    }

    private var entryButton: some View {
        Button {
            expand()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                Text("速记一条想法")
                    .font(.system(size: 12, weight: .medium))
                Spacer(minLength: 6)
                Text("灵感 / 待办 / 临时念头")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }
            .foregroundStyle(Brand.coral)
            .padding(.horizontal, 10)
            .frame(height: 34)
            .frame(maxWidth: .infinity)
            .background(Brand.coral.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Brand.coral.opacity(0.32), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("快速记录一条临时想法，保存为一条文案收藏（Enter 保存，Shift+Enter 换行，Esc 取消；双击悬浮按钮也可呼出）")
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            NoteTextEditor(
                text: $draft,
                onSave: { save() },
                onCancel: { cancel() },
                onFocusChange: { editorFocused = $0 }
            )
            .frame(minHeight: 88, maxHeight: 150)
            .padding(5)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Brand.coral.opacity(0.45), lineWidth: 1)
            )
            .overlay(alignment: .topLeading) {
                if draft.isEmpty {
                    Text("写点什么…（Enter 保存，Shift+Enter 换行，Esc 取消）")
                        .font(.system(size: 13))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .padding(.leading, 24)
                        .padding(.trailing, 10)
                        .padding(.vertical, 13)
                        .allowsHitTesting(false)
                }
            }

            HStack(spacing: 8) {
                Text("\(draft.trimmingCharacters(in: .whitespacesAndNewlines).count) 字")
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(.tertiary)
                Text("来源记为「速记」")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 6)
                Button("取消") { cancel() }
                    .keyboardShortcut(.cancelAction)
                Button("保存") { save() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .controlSize(.small)
        }
        .padding(8)
        .background(Brand.coral.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Brand.coral.opacity(0.28), lineWidth: 1)
        )
    }

    private func save() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        state.captureText(text, source: SourceInfo(app: "速记"))
        draft = ""
        editorFocused = false
        withAnimation(.easeOut(duration: 0.16)) { isExpanded = false }
    }

    private func cancel() {
        draft = ""
        editorFocused = false
        withAnimation(.easeOut(duration: 0.16)) { isExpanded = false }
    }
}
