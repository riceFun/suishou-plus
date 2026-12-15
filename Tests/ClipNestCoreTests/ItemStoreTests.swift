import XCTest
import AppKit
import SQLite3
@testable import ClipNestCore

final class ItemStoreTests: XCTestCase {
    private var dir: URL!
    private var store: ItemStore!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipNestTests-\(UUID().uuidString)", isDirectory: true)
        store = try ItemStore(directory: dir)
    }

    override func tearDownWithError() throws {
        store = nil
        try? FileManager.default.removeItem(at: dir)
    }

    func testAddTextAndFetch() throws {
        let source = SourceInfo(app: "Safari", url: "https://example.com/a", title: "示例")
        let item = try store.addText("  你好，世界  ", source: source)
        XCTAssertEqual(item.content, "你好，世界")
        XCTAssertEqual(item.type, .text)

        let items = try store.fetch()
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].id, item.id)
        XCTAssertEqual(items[0].sourceApp, "Safari")
        XCTAssertEqual(items[0].sourceTitle, "示例")
        XCTAssertEqual(try store.counts().text, 1)
    }

    func testEmptyTextThrows() {
        XCTAssertThrowsError(try store.addText("   \n "))
    }

    func testURLNormalizationAndDedupe() throws {
        let first = try store.addURL("example.com/path", title: nil, source: SourceInfo(app: "Safari"))
        XCTAssertEqual(first.url, "https://example.com/path")

        let second = try store.addURL("https://example.com/path", title: "新标题", source: SourceInfo(app: "Chrome"))
        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(second.content, "新标题")
        XCTAssertEqual(second.sourceApp, "Chrome")
        XCTAssertEqual(try store.fetch(type: .url).count, 1)
    }

    func testInvalidURLThrows() {
        XCTAssertThrowsError(try store.addURL("not a url at all"))
    }

    func testFilterAndSearch() throws {
        try store.addText("alpha 文案")
        try store.addText("beta 文案 100%")
        try store.addURL("https://swift.org", title: "Swift 官网")

        XCTAssertEqual(try store.fetch(type: .text).count, 2)
        XCTAssertEqual(try store.fetch(type: .url).count, 1)

        let found = try store.fetch(query: "swift")
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found.first?.type, .url)

        let literal = try store.fetch(query: "%")
        XCTAssertEqual(literal.count, 1)
        XCTAssertEqual(literal.first?.type, .text)

        let bySource = try store.fetch(query: "safari")
        XCTAssertTrue(bySource.isEmpty)
    }

    func testCounts() throws {
        try store.addText("t")
        try store.addURL("https://a.com")
        try store.addURL("https://b.com")
        let counts = try store.counts()
        XCTAssertEqual(counts.all, 3)
        XCTAssertEqual(counts.text, 1)
        XCTAssertEqual(counts.url, 2)
        XCTAssertEqual(counts.image, 0)
        XCTAssertEqual(counts[.url], 2)
    }

    func testImageStoreAndDelete() throws {
        let data = try makePNG(width: 4, height: 3)
        let item = try store.addImage(data: data, caption: " 截图 ", source: SourceInfo(app: "Safari"))
        XCTAssertEqual(item.type, .image)
        XCTAssertEqual(item.content, "截图")
        XCTAssertEqual(item.imageWidth, 4)
        XCTAssertEqual(item.imageHeight, 3)

        let imageURL = try XCTUnwrap(store.imageFileURL(for: item))
        XCTAssertTrue(FileManager.default.fileExists(atPath: imageURL.path))
        XCTAssertNotNil(store.image(for: item))
        XCTAssertNotNil(store.thumbnail(for: item, maxPixel: 8))

        try store.delete(id: item.id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: imageURL.path))
        XCTAssertTrue(try store.fetch().isEmpty)
    }

    func testTIFFConvertedToPNG() throws {
        let png = try makePNG(width: 2, height: 2)
        let rep = try XCTUnwrap(NSBitmapImageRep(data: png))
        let tiff = try XCTUnwrap(rep.representation(using: .tiff, properties: [:]))
        let item = try store.addImage(data: tiff)
        XCTAssertEqual(item.imageFile?.hasSuffix(".png"), true)
        XCTAssertEqual(item.imageWidth, 2)
    }

    func testInvalidImageThrows() {
        XCTAssertThrowsError(try store.addImage(data: Data("not an image".utf8)))
    }

    func testWebURLValidation() {
        XCTAssertNotNil(PasteboardReader.validWebURL("https://a.com"))
        XCTAssertNil(PasteboardReader.validWebURL("hello https://a.com"))
        XCTAssertNil(PasteboardReader.validWebURL("javascript:alert(1)"))
    }

    func testAddTextWithHTMLSnapshot() throws {
        let html = "<meta charset='utf-8'><p><b>加粗</b> 普通文字</p>"
        let item = try store.addText("加粗 普通文字", html: html)
        XCTAssertEqual(item.contentHTML, html)

        let fetched = try store.fetch()
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.contentHTML, html)
        XCTAssertEqual(fetched.first?.content, "加粗 普通文字")

        let plain = try store.addText("纯文本", html: "   ")
        XCTAssertNil(plain.contentHTML)
    }

    func testRichTextRendererKeepsStructure() throws {
        let html = """
        <h2>标题</h2>
        <p><b>加粗</b> 普通<a href="https://example.com/x">链接</a></p>
        <ul><li>条目一</li><li>条目二</li></ul>
        <pre><code>let x = 1</code></pre>
        """
        let attributed = try XCTUnwrap(RichTextRenderer.attributedString(html: html))
        let string = attributed.string
        XCTAssertTrue(string.contains("标题"))
        XCTAssertTrue(string.contains("加粗"))
        XCTAssertTrue(string.contains("链接"))
        XCTAssertTrue(string.contains("条目一"))
        XCTAssertTrue(string.contains("let x = 1"))

        var hasBold = false
        var hasLink = false
        var hasMonospace = false
        attributed.enumerateAttributes(in: NSRange(location: 0, length: attributed.length)) { attrs, range, _ in
            let piece = (string as NSString).substring(with: range)
            if let font = attrs[.font] as? NSFont {
                let traits = NSFontManager.shared.traits(of: font)
                if traits.contains(.boldFontMask), piece.contains("加粗") { hasBold = true }
                if font.fontDescriptor.symbolicTraits.contains(.monoSpace), piece.contains("let x = 1") {
                    hasMonospace = true
                }
            }
            if attrs[.link] != nil, piece.contains("链接") { hasLink = true }
        }
        XCTAssertTrue(hasBold, "加粗应保留为粗体")
        XCTAssertTrue(hasLink, "链接应保留为可点击链接")
        XCTAssertTrue(hasMonospace, "代码应保留等宽字体")
    }

    func testGroupingByDaySecondarySort() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
        }
        let items = [
            Item(type: .text, content: "13日", createdAt: date(2026, 12, 13, 9, 0)),
            Item(type: .text, content: "15日早", createdAt: date(2026, 12, 15, 8, 0)),
            Item(type: .text, content: "15日晚", createdAt: date(2026, 12, 15, 11, 30)),
            Item(type: .text, content: "14日深夜", createdAt: date(2026, 12, 14, 23, 50)),
            Item(type: .text, content: "15日午", createdAt: date(2026, 12, 15, 12, 0)),
        ]

        let groups = ItemGrouping.byDay(items, calendar: calendar)
        XCTAssertEqual(groups.count, 3)
        // 组由近到远，组内也由近到远
        XCTAssertEqual(groups.map { $0.items.map(\.content) }, [
            ["15日午", "15日晚", "15日早"],
            ["14日深夜"],
            ["13日"],
        ])
        XCTAssertEqual(calendar.startOfDay(for: groups[0].day), date(2026, 12, 15, 0, 0))
        XCTAssertEqual(calendar.startOfDay(for: groups[1].day), date(2026, 12, 14, 0, 0))
        XCTAssertEqual(calendar.startOfDay(for: groups[2].day), date(2026, 12, 13, 0, 0))
    }

    func testUpdateTextKeepsMetadataAndCanClearRichSnapshot() throws {
        let source = SourceInfo(app: "Safari", url: "https://example.com/a", title: "示例")
        let item = try store.addText("原始文案", html: "<b>原始文案</b>", source: source)

        let updated = try XCTUnwrap(try store.updateText(
            id: item.id,
            plain: "修改后的文案\n第二行",
            html: "<b>修改后的文案</b><br>第二行"
        ))
        XCTAssertEqual(updated.content, "修改后的文案\n第二行")
        XCTAssertEqual(updated.contentHTML, "<b>修改后的文案</b><br>第二行")
        XCTAssertEqual(updated.sourceApp, "Safari")
        XCTAssertEqual(updated.sourceTitle, "示例")
        XCTAssertEqual(updated.createdAt.timeIntervalSince1970, item.createdAt.timeIntervalSince1970, accuracy: 0.001)

        let fetched = try XCTUnwrap(try store.item(id: item.id))
        XCTAssertEqual(fetched.content, "修改后的文案\n第二行")

        let cleared = try XCTUnwrap(try store.updateText(id: item.id, plain: "纯文本", html: nil))
        XCTAssertNil(cleared.contentHTML)
        XCTAssertEqual(cleared.content, "纯文本")

        XCTAssertThrowsError(try store.updateText(id: item.id, plain: "   ", html: nil))
        XCTAssertNil(try store.updateText(id: UUID(), plain: "x", html: nil))

        let urlItem = try store.addURL("https://example.com/u", title: "链接")
        XCTAssertNil(try store.updateText(id: urlItem.id, plain: "x", html: nil))
    }

    func testUpdateURLKeepsMetadataAndRejectsDuplicate() throws {
        let first = try store.addURL("https://example.com/a", title: "A", source: SourceInfo(app: "Safari", title: "页A"))
        let second = try store.addURL("https://example.com/b", title: "B")

        let updated = try XCTUnwrap(try store.updateURL(id: first.id, url: "example.com/c", title: " 新标题 "))
        XCTAssertEqual(updated.url, "https://example.com/c")
        XCTAssertEqual(updated.content, "新标题")
        XCTAssertEqual(updated.sourceApp, "Safari")
        XCTAssertEqual(updated.sourceTitle, "页A")
        XCTAssertEqual(updated.createdAt.timeIntervalSince1970, first.createdAt.timeIntervalSince1970, accuracy: 0.001)

        // 改成别的网址条目已收藏的链接 → 去重报错，且原记录不变
        XCTAssertThrowsError(try store.updateURL(id: first.id, url: "https://example.com/b", title: "x")) { error in
            XCTAssertEqual(error as? StoreError, .duplicateURL)
        }
        XCTAssertEqual(try store.item(id: first.id)?.url, "https://example.com/c")

        // 无效 / 空链接
        XCTAssertThrowsError(try store.updateURL(id: first.id, url: "   ", title: "x"))
        XCTAssertThrowsError(try store.updateURL(id: first.id, url: "not a url at all", title: "x"))

        // 保存自身原有链接不算冲突；标题可清空
        let same = try XCTUnwrap(try store.updateURL(id: second.id, url: "https://example.com/b", title: "  "))
        XCTAssertEqual(same.content, "")
        XCTAssertEqual(same.url, "https://example.com/b")

        // 非网址条目不可改
        let text = try store.addText("文本")
        XCTAssertNil(try store.updateURL(id: text.id, url: "https://example.com/z", title: "z"))
        XCTAssertNil(try store.updateURL(id: UUID(), url: "https://example.com/z", title: "z"))
    }

    func testUpdateImageCaptionKeepsImageFile() throws {
        let data = try makePNG(width: 4, height: 3)
        let item = try store.addImage(data: data, caption: "原图", source: SourceInfo(app: "Safari"))

        let updated = try XCTUnwrap(try store.updateImageCaption(id: item.id, caption: " 新文案\n第二行 "))
        XCTAssertEqual(updated.content, "新文案\n第二行")
        XCTAssertEqual(updated.imageFile, item.imageFile)
        XCTAssertEqual(updated.imageWidth, 4)
        XCTAssertEqual(updated.imageHeight, 3)
        XCTAssertEqual(updated.sourceApp, "Safari")
        XCTAssertEqual(updated.createdAt.timeIntervalSince1970, item.createdAt.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertNotNil(store.image(for: updated))
        XCTAssertEqual(try store.fetch(query: "新文案").count, 1)

        // 文案可清空，图片文件仍在
        let cleared = try XCTUnwrap(try store.updateImageCaption(id: item.id, caption: "   "))
        XCTAssertEqual(cleared.content, "")
        XCTAssertNotNil(store.image(for: cleared))
        XCTAssertTrue(try store.fetch(query: "新文案").isEmpty)

        // 非图片条目不可改
        let text = try store.addText("文本")
        XCTAssertNil(try store.updateImageCaption(id: text.id, caption: "x"))
        XCTAssertNil(try store.updateImageCaption(id: UUID(), caption: "x"))
    }

    func testLockPersistsAndDefaultUnlocked() throws {
        let item = try store.addText("锁定测试")
        XCTAssertFalse(item.isLocked)

        let locked = try XCTUnwrap(try store.setLocked(id: item.id, locked: true))
        XCTAssertTrue(locked.isLocked)
        XCTAssertEqual(try store.item(id: item.id)?.isLocked, true)
        XCTAssertEqual(try store.fetch().first?.isLocked, true)

        // 编辑文案不改变锁定状态
        let edited = try XCTUnwrap(try store.updateText(id: item.id, plain: "改文案"))
        XCTAssertTrue(edited.isLocked)

        let unlocked = try XCTUnwrap(try store.setLocked(id: item.id, locked: false))
        XCTAssertFalse(unlocked.isLocked)
        XCTAssertNil(try store.setLocked(id: UUID(), locked: true))

        let image = try store.addImage(data: try makePNG(width: 2, height: 2))
        XCTAssertFalse(image.isLocked)
    }

    func testEditedAttributedRoundTripsThroughHTML() throws {
        let plain = RichTextRenderer.plainAttributed("编辑后的文案 第二行")
        let html = try XCTUnwrap(RichTextRenderer.html(from: plain))
        let attr = try XCTUnwrap(RichTextRenderer.attributedString(html: html))
        XCTAssertTrue(attr.string.contains("编辑后的文案 第二行"))
    }

    func testPasteboardReaderKeepsHTML() throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("ClipNestTest-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setString("加粗 普通", forType: .string)
        item.setString("<p><b>加粗</b> 普通</p>", forType: .html)
        pasteboard.writeObjects([item])

        let payload = PasteboardReader.read(from: pasteboard)
        guard case .text(let rich)? = payload else {
            return XCTFail("应识别为文本")
        }
        XCTAssertEqual(rich.text, "加粗 普通")
        XCTAssertEqual(rich.html, "<p><b>加粗</b> 普通</p>")
    }

    func testMigratesLegacyDatabaseWithoutHTMLColumn() throws {
        // 模拟旧版本数据库：没有 content_html 列
        let legacyDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipNestLegacy-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: legacyDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: legacyDir) }

        var db: OpaquePointer?
        let dbURL = legacyDir.appendingPathComponent("clipnest.sqlite")
        XCTAssertEqual(sqlite3_open(dbURL.path, &db), SQLITE_OK)
        let legacySQL = """
        CREATE TABLE items (
            id TEXT PRIMARY KEY NOT NULL, type TEXT NOT NULL, content TEXT NOT NULL DEFAULT '',
            url TEXT, image_file TEXT, image_width INTEGER, image_height INTEGER,
            source_app TEXT, source_url TEXT, source_title TEXT, created_at REAL NOT NULL
        );
        INSERT INTO items (id, type, content, created_at) VALUES ('11111111-1111-1111-1111-111111111111', 'text', '旧数据', 1.0);
        """
        XCTAssertEqual(sqlite3_exec(db, legacySQL, nil, nil, nil), SQLITE_OK)
        sqlite3_close(db)

        let upgraded = try ItemStore(directory: legacyDir)
        let items = try upgraded.fetch()
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.content, "旧数据")
        XCTAssertNil(items.first?.contentHTML)

        let newItem = try upgraded.addText("新数据", html: "<b>新数据</b>")
        XCTAssertEqual(newItem.contentHTML, "<b>新数据</b>")
    }

    private func makePNG(width: Int, height: Int) throws -> Data {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        return try XCTUnwrap(rep.representation(using: .png, properties: [:]))
    }
}
