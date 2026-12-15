import XCTest
import AppKit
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
