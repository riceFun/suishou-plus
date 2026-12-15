import SwiftUI
import ClipNestCore

@main
struct ClipNestApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var state = AppState.shared

    var body: some Scene {
        WindowGroup("随手+", id: "main") {
            ContentView()
                .environment(state)
                .frame(minWidth: 900, minHeight: 560)
        }
        .defaultSize(width: 1140, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .pasteboard) {
                Button("保存剪贴板到 随手+") { state.captureClipboard() }
                Button("抓取选中内容到 随手+") { state.captureSelection() }
            }
        }

        MenuBarExtra("随手+", systemImage: "tray.and.arrow.down.fill") {
            MenuBarMenu()
                .environment(state)
                .tint(Brand.coral)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
                .environment(state)
        }
    }
}
