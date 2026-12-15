import AppKit
import SwiftUI
import ClipNestCore

/// 全局悬浮收藏按钮：置顶在所有 App 窗口之上，接收拖拽（图片 / 链接 / 文字 / 文件），可拖动位置。
@MainActor
final class FloatingButtonController: NSObject, NSWindowDelegate {
    private let panel: NSPanel
    private let side: CGFloat = 84
    private let originKey = "floatingButtonOrigin"
    private var dragAnchor: NSPoint?
    private var pressLocation: NSPoint?
    private var didDrag = false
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
            pressLocation = NSEvent.mouseLocation
            didDrag = false
        case .leftMouseDragged:
            guard let anchor = dragAnchor else { return }
            let mouse = NSEvent.mouseLocation
            if let press = pressLocation, hypot(mouse.x - press.x, mouse.y - press.y) > 4 {
                didDrag = true
            }
            guard didDrag else { return }
            panel.setFrameOrigin(NSPoint(x: mouse.x - anchor.x, y: mouse.y - anchor.y))
        case .leftMouseUp:
            let wasClick = !didDrag
            let clickCount = event.clickCount
            dragAnchor = nil
            pressLocation = nil
            didDrag = false
            if wasClick {
                openMainWindow()
                // 双击：同时呼出速记编辑器
                if clickCount >= 2 {
                    AppState.shared.requestQuickNote()
                }
            } else {
                saveOrigin()
            }
        default:
            break
        }
    }

    /// 点击悬浮按钮：把主窗口带到前台；若窗口已被关闭/销毁则重新创建
    private func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = AppDelegate.shared?.mainWindow {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            if window.isVisible { return }
        }
        if let open = AppDelegate.shared?.openMainAction {
            open()
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
                AppDelegate.shared?.mainWindow?.makeKeyAndOrderFront(nil)
            }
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

    // 收藏动效状态
    @State private var badgeScale: CGFloat = 1.0
    @State private var dotFalling = false
    @State private var dotOffset: CGFloat = -30
    @State private var dotOpacity: Double = 1
    @State private var rippleActive = false
    @State private var rippleScale: CGFloat = 0.6
    @State private var rippleOpacity: Double = 0.0
    @State private var sequenceTask: Task<Void, Never>?
    @State private var pendingDropAt: Date?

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
        .scaleEffect(baseScale * badgeScale)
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
        .overlay {
            // 涟漪：收藏后从徽章边缘扩散一圈珊瑚色光环
            if rippleActive {
                Circle()
                    .stroke(Brand.coral.opacity(rippleOpacity), lineWidth: 2.5)
                    .frame(width: 54, height: 54)
                    .scaleEffect(rippleScale)
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            // 拖入时：一张小珊瑚卡片从上方「落进」巢里
            if dotFalling {
                RoundedRectangle(cornerRadius: 3.5)
                    .fill(
                        LinearGradient(
                            colors: [Brand.coralSoft, Brand.coral],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 15, height: 18)
                    .rotationEffect(.degrees(-8))
                    .offset(y: dotOffset)
                    .opacity(dotOpacity)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: 84, height: 84)
        .contentShape(Circle())
        .animation(.spring(response: 0.25, dampingFraction: 0.72), value: isTargeted)
        .animation(.easeOut(duration: 0.15), value: isHovering)
        .onHover { isHovering = $0 }
        .onDrop(of: [.image, .url, .plainText, .fileURL], isTargeted: $isTargeted) { providers in
            pendingDropAt = Date()
            DropCapture.handle(providers: providers, state: state)
            return true
        }
        .onChange(of: state.savePulse) { _, _ in
            // 任何入口保存成功（拖到按钮、⌥S、⌥V、服务、拖到主窗口）都在按钮上反馈
            let fromDrop = pendingDropAt.map { Date().timeIntervalSince($0) < 1.6 } ?? false
            pendingDropAt = nil
            runCaptureAnimation(fromDrop: fromDrop)
        }
        .contextMenu {
            Button("打开 随手+") { onOpen() }
            Button("速记一条想法") {
                onOpen()
                state.requestQuickNote()
            }
            Divider()
            Button("隐藏悬浮按钮") { onHide() }
        }
        .help("拖拽图片 / 链接 / 文字到这里收藏 · 点击打开 随手+ · 双击速记 · 按住可拖动位置")
    }

    private var baseScale: CGFloat {
        isTargeted ? 1.12 : (isHovering ? 1.06 : 1.0)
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

    /// 收藏动效：拖入 → 小卡片落入巢中；所有入口 → 徽章下压回弹 + 涟漪 + 右下角 ✓ 角标
    private func runCaptureAnimation(fromDrop: Bool) {
        sequenceTask?.cancel()

        if fromDrop {
            dotOffset = -30
            dotOpacity = 1
            dotFalling = true
            withAnimation(.easeIn(duration: 0.30)) {
                dotOffset = 14
                dotOpacity = 0
            }
        }
        withAnimation(.easeIn(duration: 0.12)) { badgeScale = 0.90 }

        sequenceTask = Task {
            if fromDrop {
                try? await Task.sleep(nanoseconds: 290_000_000)
                guard !Task.isCancelled else { return }
                dotFalling = false
            }
            rippleScale = 0.6
            rippleOpacity = 0.75
            rippleActive = true
            withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) { badgeScale = 1.0 }
            withAnimation(.easeOut(duration: 0.55)) {
                rippleScale = 1.5
                rippleOpacity = 0
            }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { justSaved = true }

            try? await Task.sleep(nanoseconds: 650_000_000)
            guard !Task.isCancelled else { return }
            rippleActive = false

            try? await Task.sleep(nanoseconds: 750_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { justSaved = false }
        }
    }
}
