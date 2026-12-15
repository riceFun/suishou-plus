import SwiftUI
import AppKit

/// 捕获 SwiftUI 主窗口的 NSWindow 并登记到 AppDelegate，
/// 供悬浮按钮点击时把主窗口重新显示出来。
struct WindowAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let window = view.window {
                    AppDelegate.shared?.mainWindow = window
                }
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let window = nsView.window, AppDelegate.shared?.mainWindow !== window {
                    AppDelegate.shared?.mainWindow = window
                }
            }
        }
    }
}
