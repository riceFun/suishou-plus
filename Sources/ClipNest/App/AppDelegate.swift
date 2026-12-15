import AppKit
import Carbon.HIToolbox
import ClipNestCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var hotKeys: HotKeyManager?

    func applicationWillFinishLaunching(_ notification: Notification) {
        // 必须在启动早期注册，系统投递 Services 请求时才能找到接收方
        NSApp.servicesProvider = ServicesProvider.shared
        NSUpdateDynamicServices()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let manager = HotKeyManager()
        // ⌥S 抓取选中内容（纯 Option 组合，不占用 ⌘ 组合）
        manager.register(keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(optionKey)) {
            MainActor.assumeIsolated {
                AppState.shared.captureSelection()
            }
        }
        // ⌥V 保存剪贴板
        manager.register(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(optionKey)) {
            MainActor.assumeIsolated {
                AppState.shared.captureClipboard()
            }
        }
        hotKeys = manager

        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
