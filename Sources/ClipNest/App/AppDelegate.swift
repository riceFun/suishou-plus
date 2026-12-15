import AppKit
import Carbon.HIToolbox
import ClipNestCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?

    private var hotKeys: HotKeyManager?
    private var floatingButton: FloatingButtonController?
    weak var mainWindow: NSWindow?

    func applicationWillFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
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
        applyFloatingButtonVisibility()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// 根据设置显示或隐藏全局悬浮按钮
    func applyFloatingButtonVisibility() {
        if AppState.shared.floatingButtonVisible {
            if floatingButton == nil {
                floatingButton = FloatingButtonController(appState: AppState.shared)
            }
            floatingButton?.show()
        } else {
            floatingButton?.hide()
        }
    }
}
