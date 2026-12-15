import AppKit
import Carbon.HIToolbox
import ClipNestCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?

    private var hotKeyManager: HotKeyManager?
    private var floatingButton: FloatingButtonController?
    weak var mainWindow: NSWindow?

    func applicationWillFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        // 必须在启动早期注册，系统投递 Services 请求时才能找到接收方
        NSApp.servicesProvider = ServicesProvider.shared
        NSUpdateDynamicServices()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        hotKeyManager = HotKeyManager()
        applyHotKeys()

        NSApp.activate(ignoringOtherApps: true)
        applyFloatingButtonVisibility()
    }

    /// 按当前配置（设置里可自定义，存 UserDefaults）重新注册两个全局热键；返回每个热键是否注册成功
    @discardableResult
    func applyHotKeys() -> [HotKeyKind: Bool] {
        guard let manager = hotKeyManager else { return [:] }
        manager.unregisterAll()
        var result: [HotKeyKind: Bool] = [:]

        let selection = AppState.shared.captureSelectionHotKey
        result[.captureSelection] = manager.register(keyCode: selection.keyCode, modifiers: selection.modifiers) {
            MainActor.assumeIsolated {
                AppState.shared.captureSelection()
            }
        }

        let clipboard = AppState.shared.saveClipboardHotKey
        result[.saveClipboard] = manager.register(keyCode: clipboard.keyCode, modifiers: clipboard.modifiers) {
            MainActor.assumeIsolated {
                AppState.shared.captureClipboard()
            }
        }
        return result
    }

    /// 录制新快捷键期间暂停全局热键，避免按键被旧热键拦截
    func suspendHotKeys() {
        hotKeyManager?.unregisterAll()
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
