import SwiftUI
import AppKit
import Carbon.HIToolbox

/// 设置页里的快捷键录制行：点击后按下新组合，Esc 取消，可恢复默认。
struct HotKeyRecorderRow: View {
    @Environment(AppState.self) private var state
    let title: String
    let config: HotKeyConfig
    let isDefault: Bool
    let onSet: (HotKeyConfig) -> Bool
    let onReset: () -> Void

    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
            HStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 12))
                Spacer(minLength: 8)
                if isRecording {
                    Text("按下新快捷键…")
                        .font(.system(size: 11))
                        .foregroundStyle(Brand.coral)
                }
                Button(action: toggleRecording) {
                    Text(isRecording ? "等待输入" : config.displayText)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .frame(minWidth: 64)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(isRecording ? Brand.coral.opacity(0.16) : Color.primary.opacity(0.07))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(isRecording ? Brand.coral : Color.clear, lineWidth: 1.5)
                        )
                        .foregroundStyle(isRecording ? Brand.coral : Color.primary)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("点击后按下新的快捷键组合（需包含 ⌘ / ⌥ / ⌃ 之一）")

                Button("恢复默认") {
                    stopRecording()
                    onReset()
                }
                .font(.system(size: 11))
                .disabled(isDefault || isRecording)
            }
        .onDisappear { stopRecording() }
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        // 录制期间暂停全局热键，避免按下现有快捷键时被 Carbon 拦截
        AppDelegate.shared?.suspendHotKeys()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated {
                handle(event)
            }
            return nil
        }
    }

    private func handle(_ event: NSEvent) {
        if event.keyCode == UInt16(kVK_Escape) {
            stopRecording()
            return
        }
        let candidate = HotKeyConfig.from(event: event)
        guard candidate.isValid else {
            state.showToast("快捷键需要至少包含 ⌘、⌥ 或 ⌃ 之一")
            return
        }
        stopRecording()
        _ = onSet(candidate)
    }

    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        guard isRecording else { return }
        isRecording = false
        // 恢复全局热键注册（若刚设置了新快捷键，这里会按新配置重新注册）
        AppDelegate.shared?.applyHotKeys()
    }
}
