import Foundation
import AppKit
import SQLite3

/// 收藏条目的统一存取入口。
public final class ItemStore: @unchecked Sendable {
    public struct Counts: Sendable, Equatable {
        public var all = 0
        public var text = 0
        public var image = 0
        public var url = 0

        public init() {}

        public subscript(type: ItemType) -> Int {
            switch type {
            case .text: return text
            case .image: return image
            case .url: return url
            }
        }
    }

    public let directory: URL
    private let database: Database
    private let images: ImageStore

    private static let columns = "id, type, content, url, image_file, image_width, image_height, source_app, source_url, source_title, created_at, content_html, locked"

    public static func defaultDirectory() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return base.appendingPathComponent("ClipNest", isDirectory: true)
    }

    public init(directory: URL) throws {
        self.directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let dbURL = directory.appendingPathComponent("clipnest.sqlite")
        self.database = try Database(url: dbURL)
        self.images = try ImageStore(directory: directory.appendingPathComponent("images", isDirectory: true))
    }

    // MARK: - 查询

    public func fetch(type: ItemType? = nil, query: String = "") throws -> [Item] {
        try database.sync { db in
            var sql = "SELECT \(Self.columns) FROM items WHERE 1 = 1"
            var args: [String] = []
            if let type {
                sql += " AND type = ?"
                args.append(type.rawValue)
            }
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                let pattern = "%\(Self.escapeLike(trimmed))%"
                sql += " AND (content LIKE ? ESCAPE '\\' OR IFNULL(url, '') LIKE ? ESCAPE '\\' OR IFNULL(source_title, '') LIKE ? ESCAPE '\\' OR IFNULL(source_app, '') LIKE ? ESCAPE '\\')"
                args.append(contentsOf: [pattern, pattern, pattern, pattern])
            }
            sql += " ORDER BY created_at DESC, id DESC"

            let stmt = try Self.prepare(sql, on: db)
            defer { sqlite3_finalize(stmt) }
            for (index, value) in args.enumerated() {
                Self.bindText(stmt, Int32(index + 1), value)
            }

            var items: [Item] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let item = Self.readItem(stmt) { items.append(item) }
            }
            return items
        }
    }

    public func item(id: UUID) throws -> Item? {
        try database.sync { db in
            let stmt = try Self.prepare("SELECT \(Self.columns) FROM items WHERE id = ? LIMIT 1", on: db)
            defer { sqlite3_finalize(stmt) }
            Self.bindText(stmt, 1, id.uuidString)
            guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
            return Self.readItem(stmt)
        }
    }

    /// 更新一条文本收藏的正文与富文本快照；保存时间、来源保持不变
    @discardableResult
    public func updateText(id: UUID, plain: String, html: String? = nil) throws -> Item? {
        let text = plain.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw StoreError.emptyContent }
        let cleanHTML = Self.cleanHTML(html)
        try database.sync { db in
            let stmt = try Self.prepare("UPDATE items SET content = ?, content_html = ? WHERE id = ? AND type = 'text'", on: db)
            defer { sqlite3_finalize(stmt) }
            Self.bindText(stmt, 1, text)
            Self.bindText(stmt, 2, cleanHTML)
            Self.bindText(stmt, 3, id.uuidString)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw StoreError.database(String(cString: sqlite3_errmsg(db)))
            }
        }
        guard let updated = try item(id: id), updated.type == .text else { return nil }
        return updated
    }

    /// 更新一条网址收藏的链接与标题；同一链接去重（不能改成其它网址条目已有的链接），保存时间与来源不变
    @discardableResult
    public func updateURL(id: UUID, url raw: String, title: String? = nil) throws -> Item? {
        let normalized = try Self.normalizeURL(raw)
        let cleanTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        try database.sync { db in
            let duplicate = try Self.prepare("SELECT id FROM items WHERE type = 'url' AND url = ? AND id != ? LIMIT 1", on: db)
            defer { sqlite3_finalize(duplicate) }
            Self.bindText(duplicate, 1, normalized)
            Self.bindText(duplicate, 2, id.uuidString)
            if sqlite3_step(duplicate) == SQLITE_ROW { throw StoreError.duplicateURL }

            let stmt = try Self.prepare("UPDATE items SET url = ?, content = ? WHERE id = ? AND type = 'url'", on: db)
            defer { sqlite3_finalize(stmt) }
            Self.bindText(stmt, 1, normalized)
            Self.bindText(stmt, 2, cleanTitle)
            Self.bindText(stmt, 3, id.uuidString)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw StoreError.database(String(cString: sqlite3_errmsg(db)))
            }
        }
        guard let updated = try item(id: id), updated.type == .url else { return nil }
        return updated
    }

    /// 更新一条图片收藏的文案 / 备注；原图文件、尺寸、保存时间与来源均不变（文案可留空）
    @discardableResult
    public func updateImageCaption(id: UUID, caption: String) throws -> Item? {
        let text = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        try database.sync { db in
            let stmt = try Self.prepare("UPDATE items SET content = ? WHERE id = ? AND type = 'image'", on: db)
            defer { sqlite3_finalize(stmt) }
            Self.bindText(stmt, 1, text)
            Self.bindText(stmt, 2, id.uuidString)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw StoreError.database(String(cString: sqlite3_errmsg(db)))
            }
        }
        guard let updated = try item(id: id), updated.type == .image else { return nil }
        return updated
    }

    /// 锁定 / 解锁一条收藏（锁定后禁止删除，由 AppState 的删除入口统一拦截）
    @discardableResult
    public func setLocked(id: UUID, locked: Bool) throws -> Item? {
        try database.sync { db in
            let stmt = try Self.prepare("UPDATE items SET locked = ? WHERE id = ?", on: db)
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int(stmt, 1, locked ? 1 : 0)
            Self.bindText(stmt, 2, id.uuidString)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw StoreError.database(String(cString: sqlite3_errmsg(db)))
            }
        }
        return try item(id: id)
    }

    public func counts() throws -> Counts {
        try database.sync { db in
            let stmt = try Self.prepare("SELECT type, COUNT(*) FROM items GROUP BY type", on: db)
            defer { sqlite3_finalize(stmt) }
            var counts = Counts()
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let raw = Self.columnText(stmt, 0), let type = ItemType(rawValue: raw) else { continue }
                let count = Int(sqlite3_column_int64(stmt, 1))
                switch type {
                case .text: counts.text = count
                case .image: counts.image = count
                case .url: counts.url = count
                }
                counts.all += count
            }
            return counts
        }
    }

    // MARK: - 写入

    @discardableResult
    public func addText(_ raw: String, html: String? = nil, source: SourceInfo = .empty) throws -> Item {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw StoreError.emptyContent }
        let item = Item(
            type: .text,
            content: text,
            contentHTML: Self.cleanHTML(html),
            sourceApp: source.app,
            sourceURL: source.url,
            sourceTitle: source.title
        )
        try insert(item)
        return item
    }

    /// 富文本快照只接受合理大小；空串或异常大的内容回退为纯文本。
    private static func cleanHTML(_ html: String?) -> String? {
        guard let html else { return nil }
        let trimmed = html.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 1_000_000 else { return nil }
        return trimmed
    }

    /// 同一 URL 视为同一条：更新标题、来源和保存时间，不新增记录。
    @discardableResult
    public func addURL(_ raw: String, title: String? = nil, source: SourceInfo = .empty) throws -> Item {
        let normalized = try Self.normalizeURL(raw)
        let cleanTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let now = Date()

        return try database.sync { db in
            let select = try Self.prepare("SELECT \(Self.columns) FROM items WHERE type = 'url' AND url = ? LIMIT 1", on: db)
            defer { sqlite3_finalize(select) }
            Self.bindText(select, 1, normalized)
            if sqlite3_step(select) == SQLITE_ROW, var existing = Self.readItem(select) {
                if !cleanTitle.isEmpty { existing.content = cleanTitle }
                existing.createdAt = now
                if let app = source.app, !app.isEmpty { existing.sourceApp = app }
                if let url = source.url, !url.isEmpty { existing.sourceURL = url }
                if let title = source.title, !title.isEmpty { existing.sourceTitle = title }
                try Self.update(existing, on: db)
                return existing
            }

            let item = Item(
                type: .url,
                content: cleanTitle,
                url: normalized,
                sourceApp: source.app,
                sourceURL: source.url,
                sourceTitle: source.title,
                createdAt: now
            )
            try Self.insert(item, on: db)
            return item
        }
    }

    @discardableResult
    public func addImage(data: Data, caption: String = "", source: SourceInfo = .empty) throws -> Item {
        let id = UUID()
        let stored = try images.store(data: data, id: id)
        let item = Item(
            id: id,
            type: .image,
            content: caption.trimmingCharacters(in: .whitespacesAndNewlines),
            imageFile: stored.file,
            imageWidth: stored.width,
            imageHeight: stored.height,
            sourceApp: source.app,
            sourceURL: source.url,
            sourceTitle: source.title
        )
        do {
            try insert(item)
        } catch {
            images.delete(file: stored.file)
            throw error
        }
        return item
    }

    public func delete(id: UUID) throws {
        try delete(ids: [id])
    }

    public func delete(ids: [UUID]) throws {
        guard !ids.isEmpty else { return }
        var files: [String] = []
        try database.sync { db in
            let select = try Self.prepare("SELECT image_file FROM items WHERE id = ?", on: db)
            defer { sqlite3_finalize(select) }
            for id in ids {
                sqlite3_reset(select)
                sqlite3_clear_bindings(select)
                Self.bindText(select, 1, id.uuidString)
                if sqlite3_step(select) == SQLITE_ROW, let file = Self.columnText(select, 0) {
                    files.append(file)
                }
            }
            let stmt = try Self.prepare("DELETE FROM items WHERE id = ?", on: db)
            defer { sqlite3_finalize(stmt) }
            for id in ids {
                sqlite3_reset(stmt)
                sqlite3_clear_bindings(stmt)
                Self.bindText(stmt, 1, id.uuidString)
                guard sqlite3_step(stmt) == SQLITE_DONE else {
                    throw StoreError.database(String(cString: sqlite3_errmsg(db)))
                }
            }
        }
        for file in files {
            images.delete(file: file)
        }
    }

    // MARK: - 图片访问（给 UI 用）

    public func image(for item: Item) -> NSImage? {
        guard let file = item.imageFile else { return nil }
        return images.image(file: file)
    }

    public func thumbnail(for item: Item, maxPixel: Int = 96) -> NSImage? {
        guard let file = item.imageFile else { return nil }
        return images.thumbnail(file: file, maxPixel: maxPixel)
    }

    public func imageFileURL(for item: Item) -> URL? {
        guard let file = item.imageFile else { return nil }
        let url = directory.appendingPathComponent("images", isDirectory: true).appendingPathComponent(file)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    // MARK: - URL 规范化

    public static func normalizeURL(_ raw: String) throws -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: "<>"))
        guard !text.isEmpty, text.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else {
            throw StoreError.invalidURL
        }
        if !text.contains("://") {
            text = "https://" + text
        }
        var url = URL(string: text)
        if url == nil, let encoded = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            url = URL(string: encoded)
        }
        guard let url,
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else {
            throw StoreError.invalidURL
        }
        return url.absoluteString
    }

    // MARK: - SQL 辅助

    private static func escapeLike(_ input: String) -> String {
        input
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }

    private static func prepare(_ sql: String, on db: OpaquePointer) throws -> OpaquePointer {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            throw StoreError.database(String(cString: sqlite3_errmsg(db)))
        }
        return stmt
    }

    private static func bindText(_ stmt: OpaquePointer, _ index: Int32, _ value: String?) {
        if let value {
            sqlite3_bind_text(stmt, index, value, -1, SQLITE_TRANSIENT)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    private static func bindInt(_ stmt: OpaquePointer, _ index: Int32, _ value: Int?) {
        if let value {
            sqlite3_bind_int64(stmt, index, Int64(value))
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    private static func columnText(_ stmt: OpaquePointer, _ index: Int32) -> String? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL,
              let text = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: text)
    }

    private static func columnInt(_ stmt: OpaquePointer, _ index: Int32) -> Int? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        return Int(sqlite3_column_int64(stmt, index))
    }

    private static func readItem(_ stmt: OpaquePointer) -> Item? {
        guard let idText = columnText(stmt, 0),
              let id = UUID(uuidString: idText),
              let typeText = columnText(stmt, 1),
              let type = ItemType(rawValue: typeText) else { return nil }
        return Item(
            id: id,
            type: type,
            content: columnText(stmt, 2) ?? "",
            contentHTML: columnText(stmt, 11),
            url: columnText(stmt, 3),
            imageFile: columnText(stmt, 4),
            imageWidth: columnInt(stmt, 5),
            imageHeight: columnInt(stmt, 6),
            sourceApp: columnText(stmt, 7),
            sourceURL: columnText(stmt, 8),
            sourceTitle: columnText(stmt, 9),
            createdAt: Date(timeIntervalSince1970: sqlite3_column_double(stmt, 10)),
            isLocked: sqlite3_column_int(stmt, 12) != 0
        )
    }

    private func insert(_ item: Item) throws {
        try database.sync { db in
            try Self.insert(item, on: db)
        }
    }

    private static func insert(_ item: Item, on db: OpaquePointer) throws {
        let sql = "INSERT INTO items (\(columns)) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        let stmt = try prepare(sql, on: db)
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, item.id.uuidString)
        bindText(stmt, 2, item.type.rawValue)
        bindText(stmt, 3, item.content)
        bindText(stmt, 4, item.url)
        bindText(stmt, 5, item.imageFile)
        bindInt(stmt, 6, item.imageWidth)
        bindInt(stmt, 7, item.imageHeight)
        bindText(stmt, 8, item.sourceApp)
        bindText(stmt, 9, item.sourceURL)
        bindText(stmt, 10, item.sourceTitle)
        sqlite3_bind_double(stmt, 11, item.createdAt.timeIntervalSince1970)
        bindText(stmt, 12, item.contentHTML)
        sqlite3_bind_int(stmt, 13, item.isLocked ? 1 : 0)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw StoreError.database(String(cString: sqlite3_errmsg(db)))
        }
    }

    private static func update(_ item: Item, on db: OpaquePointer) throws {
        let sql = "UPDATE items SET content = ?, source_app = ?, source_url = ?, source_title = ?, created_at = ? WHERE id = ?"
        let stmt = try prepare(sql, on: db)
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, item.content)
        bindText(stmt, 2, item.sourceApp)
        bindText(stmt, 3, item.sourceURL)
        bindText(stmt, 4, item.sourceTitle)
        sqlite3_bind_double(stmt, 5, item.createdAt.timeIntervalSince1970)
        bindText(stmt, 6, item.id.uuidString)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw StoreError.database(String(cString: sqlite3_errmsg(db)))
        }
    }
}
