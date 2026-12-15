import AppKit
import SwiftUI
import ClipNestCore

/// 全局悬浮收藏按钮：置顶在所有 App 窗口之上，接收拖拽（图片 / 链接 / 文字 / 文件），可拖动位置。
@MainActor
final class FloatingButtonController: NSObject, NSWindowDelegate {
    private let panel: NSPanel
    private let side: CGFloat = 68
    private let originKey = "floatingButtonOrigin"
    private var dragAnchor: NSPoint?
    private var eventMonitor: Any?

    init(appState: AppState) {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: side, height: side),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.panel = panel
        super.init()

        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.delegate = self
        panel.title = "随手+ 悬浮收藏"
        panel.isExcludedFromWindowsMenu = true

        let root = FloatingDropView(
            onOpen: { [weak self] in self?.openMainWindow() },
            onHide: { [weak self] in self?.hideByUser() }
        )
        .environment(appState)

        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(x: 0, y: 0, width: side, height: side)
        panel.contentView = hosting
        panel.setFrameOrigin(Self.restoredOrigin(side: side, key: originKey))

        // 无边框面板由本地事件监听处理拖动（非激活面板不会抢焦点）
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handleMouse(event)
            }
            return event
        }
    }

    func show() {
        ensureOnScreen()
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
        saveOrigin()
    }

    // MARK: - 位置

    private static func restoredOrigin(side: CGFloat, key: String) -> NSPoint {
        if let saved = UserDefaults.standard.string(forKey: key) {
            let point = NSPointFromString(saved)
            let rect = NSRect(origin: point, size: NSSize(width: side, height: side))
            if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(rect) }) {
                return point
            }
        }
        let frame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(x: frame.maxX - side - 20, y: frame.midY - side / 2)
    }

    private func ensureOnScreen() {
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(panel.frame) }) {
            let frame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            panel.setFrameOrigin(NSPoint(x: frame.maxX - side - 20, y: frame.midY - side / 2))
        }
    }

    private func saveOrigin() {
        UserDefaults.standard.set(NSStringFromPoint(panel.frame.origin), forKey: originKey)
    }

    func windowDidMove(_ notification: Notification) {
        saveOrigin()
    }

    // MARK: - 拖动 / 点击

    private func handleMouse(_ event: NSEvent) {
        guard event.window === panel else { return }
        switch event.type {
        case .leftMouseDown:
            dragAnchor = NSPoint(
                x: NSEvent.mouseLocation.x - panel.frame.origin.x,
                y: NSEvent.mouseLocation.y - panel.frame.origin.y
            )
        case .leftMouseDragged:
            guard let anchor = dragAnchor else { return }
            let mouse = NSEvent.mouseLocation
            panel.setFrameOrigin(NSPoint(x: mouse.x - anchor.x, y: mouse.y - anchor.y))
        case .leftMouseUp:
            dragAnchor = nil
            saveOrigin()
        default:
            break
        }
    }

    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = AppDelegate.shared?.mainWindow {
            window.makeKeyAndOrderFront(nil)
        }
    }

    private func hideByUser() {
        AppState.shared.setFloatingButtonVisible(false)
    }
}

// MARK: - 悬浮按钮视图

struct FloatingDropView: View {
    @Environment(AppState.self) private var state
    let onOpen: () -> Void
    let onHide: () -> Void

    @State private var isTargeted = false
    @State private var isHovering = false
    @State private var justSaved = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            // 与 App 图标一致的圆形徽章：暖米色底 + 同款 Logo 图形
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Brand.creamLight, Brand.creamDark],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            Circle()
                .strokeBorder(Color.white.opacity(0.85), lineWidth: 1)
            logoImage
            if isTargeted {
                Circle()
                    .strokeBorder(Brand.coral, lineWidth: 3)
                    .padding(0.5)
            }
        }
        .frame(width: 54, height: 54)
        .scaleEffect(isTargeted ? 1.12 : (isHovering ? 1.06 : 1.0))
        .overlay(alignment: .bottomTrailing) {
            if justSaved {
                ZStack {
                    Circle().fill(Color(red: 0.16, green: 0.64, blue: 0.40))
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 19, height: 19)
                .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.5))
                .offset(x: 3, y: 3)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(width: 68, height: 68)
        .contentShape(Circle())
        .animation(.spring(response: 0.25, dampingFraction: 0.72), value: isTargeted)
        .animation(.easeOut(duration: 0.15), value: isHovering)
        .animation(.easeOut(duration: 0.15), value: justSaved)
        .onHover { isHovering = $0 }
        .onTapGesture { onOpen() }
        .onDrop(of: [.image, .url, .plainText, .fileURL], isTargeted: $isTargeted) { providers in
            DropCapture.handle(providers: providers, state: state)
            flashSaved()
            return true
        }
        .contextMenu {
            Button("打开 随手+") { onOpen() }
            Button("隐藏悬浮按钮") { onHide() }
        }
        .help("拖拽图片 / 链接 / 文字到这里收藏 · 点击打开 随手+ · 按住可拖动位置")
    }

    @ViewBuilder
    private var logoImage: some View {
        if let mark = Brand.logoMark {
            Image(nsImage: mark)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 54, height: 54)
                .clipShape(Circle())
        } else {
            Image(systemName: "tray.and.arrow.down.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Brand.coral)
        }
    }

    private func flashSaved() {
        justSaved = true
        resetTask?.cancel()
        resetTask = Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled else { return }
            justSaved = false
        }
    }
}
