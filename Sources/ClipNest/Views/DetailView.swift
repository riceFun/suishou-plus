import SwiftUI
import ClipNestCore

struct DetailView: View {
    @Environment(AppState.self) private var state
    @State private var showRichText = true

    // 文案编辑状态
    @State private var isEditing = false
    @State private var editItemID: UUID?
    @State private var editingHasHTML = false
    @State private var editorInitial: NSAttributedString?
    @State private var latestEdit: NSAttributedString?
    @State private var saveTask: Task<Void, Never>?

    // 网址编辑状态
    @State private var isEditingURL = false
    @State private var urlDraft = ""
    @State private var titleDraft = ""
    @State private var urlError: String?
    @FocusState private var urlTitleFocused: Bool

    // 图片文案编辑状态
    @State private var isEditingImage = false
    @State private var captionDraft = ""
    @State private var captionEditorFocused = false

    var body: some View {
        if let item = state.selectedItem {
            VStack(spacing: 0) {
                header(for: item)
                Divider()
                preview(for: item)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                MetadataBar(item: item)
            }
            .onChange(of: item.id) { _, _ in
                flushEditing()
                showRichText = true
                isEditing = false
                editItemID = nil
                editingHasHTML = false
                editorInitial = nil
                latestEdit = nil
                isEditingURL = false
                urlDraft = ""
                titleDraft = ""
                urlError = nil
                isEditingImage = false
                captionDraft = ""
            }
        } else {
            DetailEmptyView()
        }
    }

    // MARK: - 顶部操作栏

    private func header(for item: Item) -> some View {
        HStack(spacing: 8) {
            Image(systemName: item.type.symbolName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(item.type.title)
                .font(.system(size: 12, weight: .semibold))
            Text(item.timeText)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(.secondary)
            if item.type == .text, item.contentHTML != nil, !isEditing {
                Picker("显示方式", selection: $showRichText) {
                    Text("排版").tag(true)
                    Text("纯文本").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 112)
                .help("切换原文排版与纯文本预览")
            }
            Spacer(minLength: 8)
            actions(for: item)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func actions(for item: Item) -> some View {
        switch item.type {
        case .text:
            if isEditing {
                Button { finishEditing() } label: {
                    Label("完成", systemImage: "checkmark.circle.fill")
                }
                .help("完成编辑（修改会自动保存）")
            } else {
                Button { startEditing(item) } label: {
                    Label("编辑", systemImage: "pencil")
                }
                .help("编辑这条文案")
            }
            Button { state.copy(item) } label: {
                Label("复制文案", systemImage: "doc.on.doc")
            }
        case .image:
            if isEditingImage {
                Button("取消") { cancelImageEdit() }
                    .help("取消编辑")
                Button { saveImageEdit(item) } label: {
                    Label("保存", systemImage: "checkmark.circle.fill")
                }
                .help("保存图片文案")
            } else {
                Button { startImageEdit(item) } label: {
                    Label("编辑", systemImage: "pencil")
                }
                .help("编辑图片文案 / 备注")
                Button { state.reveal(item) } label: {
                    Label("Finder", systemImage: "folder")
                }
                .help("在 Finder 中显示")
                Button { state.copy(item) } label: {
                    Label("复制", systemImage: "doc.on.doc")
                }
                .help("复制图片")
            }
        case .url:
            if isEditingURL {
                Button("取消") { cancelURLEdit() }
                    .help("取消编辑")
                Button { saveURLEdit(item) } label: {
                    Label("保存", systemImage: "checkmark.circle.fill")
                }
                .help("保存标题与链接修改")
            } else {
                Button { startURLEdit(item) } label: {
                    Label("编辑", systemImage: "pencil")
                }
                .help("编辑标题与链接")
                Button { state.openURL(item.url) } label: {
                    Label("打开", systemImage: "arrow.up.right.square")
                }
                .help("打开链接")
                Button { state.copy(item) } label: {
                    Label("复制", systemImage: "doc.on.doc")
                }
                .help("复制链接")
            }
        }
        Button { state.toggleLock(item) } label: {
            Label(item.isLocked ? "解锁" : "锁定", systemImage: item.isLocked ? "lock.fill" : "lock.open")
                .labelStyle(.iconOnly)
                .foregroundStyle(item.isLocked ? Brand.coral : Color.secondary)
        }
        .help(item.isLocked ? "已锁定：删除前需先解锁（点击解锁）" : "锁定，防止误删")
        Button(role: .destructive) { state.delete(item) } label: {
            Label("删除", systemImage: "trash")
        }
        .tint(item.isLocked ? Color.secondary : nil)
        .help(item.isLocked ? "已锁定，请先解锁后删除" : "删除这条收藏")
    }

    // MARK: - 预览

    @ViewBuilder
    private func preview(for item: Item) -> some View {
        switch item.type {
        case .text:
            textPreview(for: item)
        case .image:
            imagePreview(for: item)
        case .url:
            urlPreview(for: item)
        }
    }

    @ViewBuilder
    private func textPreview(for item: Item) -> some View {
        if isEditing, let initial = editorInitial {
            RichTextEditor(attributed: initial) { updated in
                handleEditorChange(updated)
            }
            .id(editItemID)
        } else if showRichText, let html = item.contentHTML, let attributed = RichTextRenderer.attributedString(html: html) {
            RichTextPreview(attributed: attributed) { url in
                NSWorkspace.shared.open(url)
            }
        } else {
            ScrollView {
                Text(item.content)
                    .font(.system(size: 14))
                    .lineSpacing(5)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(22)
            }
        }
    }

    // MARK: - 编辑文案

    private func startEditing(_ item: Item) {
        guard item.type == .text else { return }
        editingHasHTML = item.contentHTML != nil
        let attributed: NSAttributedString
        if let html = item.contentHTML, let rich = RichTextRenderer.attributedString(html: html) {
            attributed = rich
        } else {
            attributed = RichTextRenderer.plainAttributed(item.content)
        }
        editorInitial = attributed
        latestEdit = attributed
        editItemID = item.id
        isEditing = true
    }

    private func handleEditorChange(_ updated: NSAttributedString) {
        latestEdit = updated
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled else { return }
            commitEdit(announce: false)
        }
    }

    /// 立即保存当前编辑内容
    private func commitEdit(announce: Bool) {
        guard let id = editItemID, let attributed = latestEdit else { return }
        let plain = attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !plain.isEmpty else {
            if announce { state.showToast("内容不能为空，未保存") }
            return
        }
        let html = editingHasHTML ? RichTextRenderer.html(from: attributed) : nil
        state.updateText(id: id, plain: plain, html: html, announce: announce)
    }

    private func flushEditing() {
        saveTask?.cancel()
        saveTask = nil
        guard isEditing else { return }
        commitEdit(announce: false)
    }

    private func finishEditing() {
        saveTask?.cancel()
        saveTask = nil
        commitEdit(announce: true)
        isEditing = false
        editItemID = nil
        editingHasHTML = false
        editorInitial = nil
        latestEdit = nil
    }

    // MARK: - 编辑网址

    private func startURLEdit(_ item: Item) {
        guard item.type == .url else { return }
        urlDraft = item.url ?? ""
        titleDraft = item.content
        urlError = nil
        isEditingURL = true
        DispatchQueue.main.async { urlTitleFocused = true }
    }

    private func cancelURLEdit() {
        isEditingURL = false
        urlDraft = ""
        titleDraft = ""
        urlError = nil
    }

    private func saveURLEdit(_ item: Item) {
        let raw = urlDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            urlError = "链接不能为空"
            return
        }
        do {
            _ = try ItemStore.normalizeURL(raw)
        } catch {
            urlError = error.localizedDescription
            return
        }
        urlError = nil
        if state.updateURL(id: item.id, url: raw, title: titleDraft) {
            isEditingURL = false
            urlDraft = ""
            titleDraft = ""
        } else {
            urlError = "未能保存：该链接可能已在收藏中，或保存失败"
        }
    }

    /// 编辑中也保留跳转能力：打开输入框里当前的链接
    private func openDraftURL() {
        let raw = urlDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            urlError = "链接不能为空"
            return
        }
        let withScheme = raw.contains("://") ? raw : "https://\(raw)"
        guard let url = URL(string: withScheme) else {
            urlError = "链接格式无法打开"
            return
        }
        urlError = nil
        NSWorkspace.shared.open(url)
    }

    /// 编辑中也保留复制能力：复制输入框里当前的链接
    private func copyDraftURL() {
        let raw = urlDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(raw, forType: .string)
        state.showToast("已复制到剪贴板")
    }

    private func urlEditForm(for item: Item) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("编辑网址收藏")
                .font(.system(size: 13, weight: .semibold))
            VStack(alignment: .leading, spacing: 5) {
                Text("标题 / 备注")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                TextField("给链接起个名字（可留空，默认显示网址）", text: $titleDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .focused($urlTitleFocused)
                    .onSubmit { saveURLEdit(item) }
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("链接")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                TextField("https://…", text: $urlDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .onSubmit { saveURLEdit(item) }
            }
            if let urlError {
                Label(urlError, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
            }
            HStack(spacing: 8) {
                Button { saveURLEdit(item) } label: {
                    Label("保存修改", systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                Button("取消") { cancelURLEdit() }
                Divider().frame(height: 14)
                Button { openDraftURL() } label: {
                    Label("打开链接", systemImage: "arrow.up.right.square")
                }
                .help("打开输入框里当前的链接")
                Button { copyDraftURL() } label: {
                    Label("复制链接", systemImage: "doc.on.doc")
                }
                .help("复制输入框里当前的链接")
            }
            .controlSize(.small)
            Text("回车或点「保存」生效；编辑时「打开链接 / 复制链接」使用输入框里当前的内容，保存后恢复顶部按钮。")
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(24)
    }

    @ViewBuilder
    private func imagePreview(for item: Item) -> some View {
        if isEditingImage {
            imageEditPreview(for: item)
        } else {
            imageDisplayPreview(for: item)
        }
    }

    private func imageDisplayPreview(for item: Item) -> some View {
        VStack(spacing: 0) {
            imageArea(for: item)
            if !item.content.isEmpty {
                Divider()
                ScrollView {
                    Text(item.content)
                        .font(.system(size: 13))
                        .lineSpacing(4)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                }
                .frame(maxHeight: 110)
                .background(Color.primary.opacity(0.025))
            }
        }
    }

    @ViewBuilder
    private func imageArea(for item: Item) -> some View {
        if let image = state.store.image(for: item) {
            GeometryReader { geo in
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height)
            }
            .padding(20)
        } else {
            ContentUnavailableView(
                "图片文件缺失",
                systemImage: "photo.badge.exclamationmark",
                description: Text("本地图片文件可能已被移动或删除")
            )
        }
    }

    // MARK: - 编辑图片文案

    private func startImageEdit(_ item: Item) {
        guard item.type == .image else { return }
        captionDraft = item.content
        captionEditorFocused = false
        isEditingImage = true
    }

    private func cancelImageEdit() {
        isEditingImage = false
        captionDraft = ""
        captionEditorFocused = false
    }

    private func saveImageEdit(_ item: Item) {
        if state.updateImageCaption(id: item.id, caption: captionDraft, announce: true) {
            isEditingImage = false
            captionDraft = ""
            captionEditorFocused = false
        }
    }

    private func imageEditPreview(for item: Item) -> some View {
        VStack(spacing: 0) {
            // 顶部编辑区：与网址编辑表单同结构（标题 + 输入框 + 保存/取消 + 辅助操作）
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("编辑图片收藏")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("\(captionDraft.trimmingCharacters(in: .whitespacesAndNewlines).count) 字")
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text("文案 / 备注")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    NoteTextEditor(
                        text: $captionDraft,
                        onSave: { saveImageEdit(item) },
                        onCancel: { cancelImageEdit() },
                        onFocusChange: { captionEditorFocused = $0 }
                    )
                    .frame(minHeight: 56, maxHeight: 110)
                    .padding(4)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                    )
                    .overlay(alignment: .topLeading) {
                        if captionDraft.isEmpty {
                            Text("给这张图片写点文案 / 备注（可留空，Enter 保存，Shift+Enter 换行，Esc 取消）…")
                                .font(.system(size: 13))
                                .foregroundStyle(.tertiary)
                                .lineLimit(2)
                                .padding(.leading, 24)
                                .padding(.trailing, 10)
                                .padding(.vertical, 12)
                                .allowsHitTesting(false)
                        }
                    }
                }
                HStack(spacing: 8) {
                    Button { saveImageEdit(item) } label: {
                        Label("保存修改", systemImage: "checkmark")
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                    Button("取消") { cancelImageEdit() }
                    Divider().frame(height: 14)
                    Button { state.reveal(item) } label: {
                        Label("Finder", systemImage: "folder")
                    }
                    .help("在 Finder 中显示")
                    Button { state.copy(item) } label: {
                        Label("复制", systemImage: "doc.on.doc")
                    }
                    .help("复制图片")
                }
                .controlSize(.small)
                Text("Enter 保存修改，Shift+Enter 换行，Esc 取消；只更新文案，原图文件不变。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

            imageArea(for: item)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func urlPreview(for item: Item) -> some View {
        if isEditingURL {
            urlEditForm(for: item)
        } else {
            urlDisplayPreview(for: item)
        }
    }

    private func urlDisplayPreview(for item: Item) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Brand.teal.opacity(0.14))
                        .frame(width: 46, height: 46)
                    Image(systemName: "globe")
                        .font(.system(size: 20))
                        .foregroundStyle(Brand.teal)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.displayTitle)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(3)
                        .textSelection(.enabled)
                    if let url = item.url {
                        Text(url)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .lineLimit(3)
                    }
                }
            }
            HStack(spacing: 10) {
                Button { state.openURL(item.url) } label: {
                    Label("打开链接", systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.borderedProminent)
                Button { state.copy(item) } label: {
                    Label("复制链接", systemImage: "doc.on.doc")
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(24)
    }
}

// MARK: - 元数据栏

struct MetadataBar: View {
    @Environment(AppState.self) private var state
    let item: Item

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            row(label: "保存时间") {
                Text(item.timeText)
                    .font(.system(size: 11).monospacedDigit())
            }
            row(label: "来源") {
                Text(item.sourceApp ?? "未记录")
                    .font(.system(size: 11))
            }
            if let sourceURL = item.sourceURL {
                row(label: "来源页面") {
                    Button {
                        state.openURL(sourceURL)
                    } label: {
                        Text(sourceLabel(sourceURL))
                            .font(.system(size: 11))
                            .foregroundStyle(Brand.coral)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .buttonStyle(.plain)
                    .help(sourceURL)
                }
            }
            if item.type == .image, let width = item.imageWidth, let height = item.imageHeight {
                row(label: "尺寸") {
                    Text("\(width) × \(height) 像素")
                        .font(.system(size: 11))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.bar)
    }

    private func row(label: String, @ViewBuilder value: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 56, alignment: .leading)
            value()
            Spacer(minLength: 0)
        }
    }

    private func sourceLabel(_ sourceURL: String) -> String {
        let host = URL(string: sourceURL)?.host ?? sourceURL
        if let title = item.sourceTitle, !title.isEmpty {
            return "\(title) · \(host)"
        }
        return sourceURL
    }
}

// MARK: - 未选中状态

struct DetailEmptyView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray.and.arrow.down")
                .font(.system(size: 38, weight: .ultraLight))
                .foregroundStyle(.secondary)
            Text("选择一条收藏查看预览")
                .font(.system(size: 15, weight: .medium))
            VStack(alignment: .leading, spacing: 8) {
                tip(state.captureSelectionHotKey.displayText, "抓取当前选中的文案；没有选中时保存当前页网址")
                tip(state.saveClipboardHotKey.displayText, "保存剪贴板里的文案、图片或网址")
                tip("右键 ▸ 服务", "Safari 中选中文字或图片：收藏到 随手+")
                tip("拖拽", "把图片、链接或文字拖进窗口即可保存")
            }
            .padding(14)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func tip(_ key: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(key)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }
}
