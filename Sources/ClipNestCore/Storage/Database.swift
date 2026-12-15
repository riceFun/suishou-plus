import Foundation
import SQLite3

public enum StoreError: LocalizedError, Equatable {
    case database(String)
    case image(String)
    case emptyContent
    case invalidURL
    case duplicateURL

    public var errorDescription: String? {
        switch self {
        case .database(let message): return "数据库错误：\(message)"
        case .image(let message): return "图片处理失败：\(message)"
        case .emptyContent: return "没有可保存的内容"
        case .invalidURL: return "不是有效的网址"
        case .duplicateURL: return "该链接已在收藏中"
        }
    }
}

let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// 对系统 libsqlite3 的极薄封装：单连接 + 串行队列。
final class Database {
    private var handle: OpaquePointer?
    private let queue = DispatchQueue(label: "com.clipnest.database")

    init(url: URL) throws {
        var db: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        guard sqlite3_open_v2(url.path, &db, flags, nil) == SQLITE_OK, let opened = db else {
            let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "未知错误"
            if let db { sqlite3_close(db) }
            throw StoreError.database("打开失败：\(message)")
        }
        self.handle = opened
        try exec("PRAGMA journal_mode=WAL;")
        try exec("PRAGMA synchronous=NORMAL;")
        try migrate()
    }

    deinit {
        if let handle { sqlite3_close(handle) }
    }

    func sync<T>(_ body: (OpaquePointer) throws -> T) throws -> T {
        try queue.sync {
            guard let handle else { throw StoreError.database("数据库未打开") }
            return try body(handle)
        }
    }

    func exec(_ sql: String) throws {
        try sync { db in
            var err: UnsafeMutablePointer<CChar>?
            if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK {
                let message = err.map { String(cString: $0) } ?? "未知错误"
                if let err { sqlite3_free(err) }
                throw StoreError.database(message)
            }
        }
    }

    private func migrate() throws {
        try exec("""
        CREATE TABLE IF NOT EXISTS items (
            id TEXT PRIMARY KEY NOT NULL,
            type TEXT NOT NULL,
            content TEXT NOT NULL DEFAULT '',
            content_html TEXT,
            url TEXT,
            image_file TEXT,
            image_width INTEGER,
            image_height INTEGER,
            source_app TEXT,
            source_url TEXT,
            source_title TEXT,
            created_at REAL NOT NULL,
            locked INTEGER NOT NULL DEFAULT 0
        );
        CREATE INDEX IF NOT EXISTS idx_items_created ON items(created_at DESC);
        CREATE INDEX IF NOT EXISTS idx_items_type_created ON items(type, created_at DESC);
        CREATE UNIQUE INDEX IF NOT EXISTS idx_items_url ON items(url) WHERE type = 'url' AND url IS NOT NULL;
        """)
        // 旧库升级：补上 content_html 列
        if try !columnExists(table: "items", column: "content_html") {
            try exec("ALTER TABLE items ADD COLUMN content_html TEXT;")
        }
        // 旧库升级：补上 locked 列（默认未锁定）
        if try !columnExists(table: "items", column: "locked") {
            try exec("ALTER TABLE items ADD COLUMN locked INTEGER NOT NULL DEFAULT 0;")
        }
    }

    private func columnExists(table: String, column: String) throws -> Bool {
        try sync { db in
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "PRAGMA table_info(\(table))", -1, &stmt, nil) == SQLITE_OK, let stmt else {
                return false
            }
            defer { sqlite3_finalize(stmt) }
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let text = sqlite3_column_text(stmt, 1), String(cString: text) == column {
                    return true
                }
            }
            return false
        }
    }
}
