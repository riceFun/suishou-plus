import SwiftUI
import Observation
import AppKit
import ClipNestCore

@MainActor
@Observable
final class AppState {
    static let shared = AppState()

    let store: ItemStore

    var items: [Item] = []
    var counts: ItemStore.Counts = .init()
    var filter: ItemType?
    var searchText: String = ""
    var selectedID: UUID?
    var toast: String?
    var startupError: String?
    var accessibilityTrusted: Bool = SelectionReader.isAccessibilityTrusted
    /// 是否开启「按日期分组」排序（持久化到 UserDefaults）
    var groupByDate: Bool = UserDefaults.standard.bool(forKey: "groupByDate")
    /// 每次成功保存收藏自增，供悬浮按钮等播放「已收进」动效
    var savePulse: Int = 0
    /// 请求打开「速记」编辑器的计数（悬浮按钮双击等触发，速记视图监听后展开并聚焦）
    var quickNoteRequest: Int = 0
    /// 今天零点：跨天自动更新，供日期分组组头判断「今天 / 昨天」（避免应用跨夜运行后旧日期仍显示「今天」）
    var todayStart: Date = Calendar.current.startOfDay(for: Date())
    @ObservationIgnored private var dayRolloverTimer: Timer?

    func requestQuickNote() {
        quickNoteRequest += 1
    }
    /// 可自定义的全局热键（持久化到 UserDefaults）
    var captureSelectionHotKey: HotKeyConfig = HotKeyStore.load(.captureSelection)
    var saveClipboardHotKey: HotKeyConfig = HotKeyStore.load(.saveClipboard)

    /// 修改快捷键；与另一个冲突或被系统/其他 App 占用时回滚并返回 false
    @discardableResult
    func setHotKey(_ kind: HotKeyKind, to config: HotKeyConfig) -> Bool {
        guard config.isValid else { return false }
        let other = kind == .captureSelection ? saveClipboardHotKey : captureSelectionHotKey
        guard other != config else {
            showToast("与另一个快捷键冲突")
            return false
        }
        let old = kind == .captureSelection ? captureSelectionHotKey : saveClipboardHotKey
        guard old != config else { return true }

        if kind == .captureSelection {
            captureSelectionHotKey = config
        } else {
            saveClipboardHotKey = config
        }
        HotKeyStore.save(kind, config)

        if AppDelegate.shared?.applyHotKeys()[kind] == false {
            if kind == .captureSelection {
                captureSelectionHotKey = old
            } else {
                saveClipboardHotKey = old
            }
            HotKeyStore.save(kind, old)
            AppDelegate.shared?.applyHotKeys()
            showToast("该快捷键已被系统或其他应用占用，换一个试试")
            return false
        }
        showToast("快捷键已改为 \(config.displayText)")
        return true
    }

    @discardableResult
    func resetHotKey(_ kind: HotKeyKind) -> Bool {
        setHotKey(kind, to: kind.defaultConfig)
    }

    /// 保存对文本收藏的编辑（自动保存时 announce=false 不弹提示）
    /// 保存对图片收藏的编辑（文案 / 备注；原图不变）
    @discardableResult
    func updateImageCaption(id: UUID, caption: String, announce: Bool = true) -> Bool {
        do {
            guard let updated = try store.updateImageCaption(id: id, caption: caption), updated.type == .image else {
                return false
            }
            reload()
            selectedID = updated.id
            if announce { showToast("已保存修改") }
            return true
        } catch {
            if announce { showToast("保存失败：\(error.localizedDescription)") }
            return false
        }
    }

    /// 保存对网址收藏的编辑（标题 + 链接；校验有效性并去重）
    @discardableResult
    func updateURL(id: UUID, url: String, title: String?) -> Bool {
        do {
            guard let updated = try store.updateURL(id: id, url: url, title: title), updated.type == .url else {
                return false
            }
            reload()
            selectedID = updated.id
            showToast("已保存修改")
            return true
        } catch {
            showToast(error.localizedDescription)
            return false
        }
    }

    @discardableResult
    func updateText(id: UUID, plain: String, html: String?, announce: Bool = true) -> Bool {
        do {
            guard let updated = try store.updateText(id: id, plain: plain, html: html), updated.type == .text else {
                return false
            }
            reload()
            selectedID = updated.id
            if announce { showToast("已保存修改") }
            return true
        } catch {
            if announce { showToast("保存失败：\(error.localizedDescription)") }
            return false
        }
    }
    /// 是否显示全局悬浮收藏按钮（未设置过时默认显示）
    var floatingButtonVisible: Bool = {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "floatingButtonVisible") == nil { return true }
        return defaults.bool(forKey: "floatingButtonVisible")
    }()

    func setFloatingButtonVisible(_ visible: Bool) {
        floatingButtonVisible = visible
        UserDefaults.standard.set(visible, forKey: "floatingButtonVisible")
        AppDelegate.shared?.applyFloatingButtonVisibility()
    }

    @ObservationIgnored private var toastTask: Task<Void, Never>?

    private init() {
        let base: URL
        do {
            base = try ItemStore.defaultDirectory()
        } catch {
            base = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
                .appendingPathComponent("ClipNest", isDirectory: true)
        }
        do {
            store = try ItemStore(directory: base)
        } catch {
            let fallback = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
                .appendingPathComponent("ClipNest-fallback", isDirectory: true)
            // 临时目录都打不开属于不可恢复的环境问题
            store = try! ItemStore(directory: fallback)
            startupError = "默认数据目录不可用，已回退到临时目录：\(error.localizedDescription)"
        }
        reload()
        scheduleDayRollover()
    }

    /// 跨过零点时自动刷新 todayStart，让分组组头从「今天」正确变为「昨天」/ 普通日期
    func refreshToday() {
        let start = Calendar.current.startOfDay(for: Date())
        if start != todayStart { todayStart = start }
    }

    private func scheduleDayRollover() {
        dayRolloverTimer?.invalidate()
        let calendar = Calendar.current
        let tomorrowStart = calendar.startOfDay(for: Date().addingTimeInterval(26 * 3600))
        let interval = max(1, tomorrowStart.timeIntervalSinceNow + 1)
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.refreshToday()
                self?.scheduleDayRollover()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        dayRolloverTimer = timer
    }

    // MARK: - 查询与筛选

    var selectedItem: Item? {
        guard let selectedID else { return nil }
        return items.first { $0.id == selectedID }
    }

    var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 按日期分组后的列表（仅 groupByDate 开启时使用）
    var groupedItems: [DayGroup] {
        ItemGrouping.byDay(items)
    }

    func toggleGroupByDate() {
        groupByDate.toggle()
        UserDefaults.standard.set(groupByDate, forKey: "groupByDate")
    }

    func reload() {
        refreshToday()
        do {
            items = try store.fetch(type: filter, query: searchText)
            counts = try store.counts()
            if let selectedID, !items.contains(where: { $0.id == selectedID }) {
                self.selectedID = nil
            }
        } catch {
            showToast("读取失败：\(error.localizedDescription)")
        }
    }

    func setFilter(_ type: ItemType?) {
        guard filter != type else { return }
        filter = type
        reload()
    }

    func refreshAccessibility() {
        accessibilityTrusted = SelectionReader.isAccessibilityTrusted
    }

    // MARK: - 保存

    func captureText(_ text: String, html: String? = nil, source: SourceInfo) {
        do {
            let item = try store.addText(text, html: html, source: source)
            didSave(item)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func captureURL(_ raw: String, title: String?, source: SourceInfo) {
        do {
            let item = try store.addURL(raw, title: title, source: source)
            didSave(item)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func captureImage(data: Data, caption: String = "", source: SourceInfo) {
        do {
            let item = try store.addImage(data: data, caption: caption, source: source)
            didSave(item)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    func capturePayload(_ payload: PasteboardPayload, source: SourceInfo) {
        switch payload {
        case .text(let rich):
            captureText(rich.text, html: rich.html, source: source)
        case .url(let url, let title):
            captureURL(url.absoluteString, title: title, source: source)
        case .image(let data, let caption):
            captureImage(data: data, caption: caption, source: source)
        }
    }

    /// 全局快捷键 ⌥V：保存剪贴板当前内容。
    func captureClipboard() {
        guard let payload = PasteboardReader.read() else {
            showToast("剪贴板里没有可保存的内容")
            return
        }
        let source = PageContext.current()
        capturePayload(payload, source: source)
    }

    /// 全局快捷键 ⌥S：抓取当前选中内容；没有选中文本时保存当前页网址。
    func captureSelection() {
        let capture = SelectionReader.capture()
        let snapshot = capture.snapshot
        let source = SourceInfo(app: snapshot.appName, url: snapshot.pageURL, title: snapshot.pageTitle)

        // 模拟 ⌘C 拿到了完整内容（文本带 HTML 排版 / 图片 / 链接）
        if let payload = capture.payload {
            capturePayload(payload, source: source)
            return
        }
        // 没有可复制内容时退回 AX 读到的选中文本
        if let text = snapshot.text {
            captureText(text, source: source)
            return
        }
        if let pageURL = snapshot.pageURL {
            captureURL(pageURL, title: snapshot.pageTitle, source: source)
            return
        }
        if !SelectionReader.isAccessibilityTrusted {
            showToast("需要辅助功能权限才能读取选中内容，请到设置中授权")
        } else {
            showToast("没有选中可保存的内容")
        }
    }

    private func didSave(_ item: Item) {
        if let filter, filter != item.type {
            self.filter = nil
        }
        selectedID = item.id
        reload()
        savePulse += 1
        switch item.type {
        case .text: showToast("已收藏文案")
        case .image: showToast("已收藏图片")
        case .url: showToast("已收藏网址")
        }
    }

    // MARK: - 删除

    func deleteSelected() {
        guard let item = selectedItem else { return }
        delete(item)
    }

    /// 锁定 / 解锁（锁定后禁止删除，列表中删除按钮置灰）
    func toggleLock(_ item: Item) {
        do {
            let target = !item.isLocked
            guard let updated = try store.setLocked(id: item.id, locked: target) else { return }
            reload()
            selectedID = updated.id
            showToast(target ? "已锁定，删除前需先解锁" : "已解锁")
        } catch {
            showToast("操作失败：\(error.localizedDescription)")
        }
    }

    func delete(_ item: Item) {
        if item.isLocked {
            showToast("文档被锁，请先解锁")
            return
        }
        do {
            try store.delete(id: item.id)
            if selectedID == item.id { selectedID = nil }
            reload()
            showToast("已删除")
        } catch {
            showToast("删除失败：\(error.localizedDescription)")
        }
    }

    // MARK: - 条目操作

    func copy(_ item: Item) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch item.type {
        case .text:
            pasteboard.setString(item.content, forType: .string)
        case .url:
            pasteboard.setString(item.url ?? "", forType: .string)
        case .image:
            guard let image = store.image(for: item) else { return }
            pasteboard.writeObjects([image])
        }
        showToast("已复制到剪贴板")
    }

    func openURL(_ string: String?) {
        guard let string, let url = URL(string: string) else { return }
        NSWorkspace.shared.open(url)
    }

    func reveal(_ item: Item) {
        if let fileURL = store.imageFileURL(for: item) {
            NSWorkspace.shared.activateFileViewerSelecting([fileURL])
        }
    }

    func openDataDirectory() {
        NSWorkspace.shared.open(store.directory)
    }

    // MARK: - 提示

    func showToast(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }
}
