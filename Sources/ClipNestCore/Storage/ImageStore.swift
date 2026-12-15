import Foundation
import AppKit
import ImageIO

public struct StoredImage: Sendable {
    public let file: String
    public let width: Int
    public let height: Int
}

/// 图片文件本地存储：PNG/JPEG/GIF/HEIC 原样保存，其余格式统一转 PNG。
final class ImageStore {
    let directory: URL
    // 缩略图与整图分开缓存，并按解码后的字节数设上限，长期浏览大量图片也不会无限吃内存
    private let thumbCache = NSCache<NSString, NSImage>()
    private let imageCache = NSCache<NSString, NSImage>()

    init(directory: URL) throws {
        self.directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        thumbCache.countLimit = 400
        thumbCache.totalCostLimit = 16 * 1024 * 1024
        imageCache.countLimit = 12
        imageCache.totalCostLimit = 48 * 1024 * 1024
    }

    func url(forFile file: String) -> URL {
        directory.appendingPathComponent(file)
    }

    func store(data: Data, id: UUID) throws -> StoredImage {
        guard !data.isEmpty else { throw StoreError.image("空数据") }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw StoreError.image("无法识别的内容")
        }

        var width = 0
        var height = 0
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            width = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
            height = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        }

        let uti = (CGImageSourceGetType(source) as String?) ?? ""
        let nativeExt: String?
        switch uti {
        case "public.png": nativeExt = "png"
        case "public.jpeg": nativeExt = "jpg"
        case "com.compuserve.gif": nativeExt = "gif"
        case "public.heic": nativeExt = "heic"
        case "public.heif": nativeExt = "heif"
        default: nativeExt = nil
        }

        let ext: String
        let finalData: Data
        if let nativeExt {
            ext = nativeExt
            finalData = data
        } else {
            guard let rep = NSBitmapImageRep(data: data),
                  let png = rep.representation(using: .png, properties: [:]) else {
                throw StoreError.image("无法转换图片格式")
            }
            ext = "png"
            finalData = png
        }

        let file = "\(id.uuidString).\(ext)"
        try finalData.write(to: url(forFile: file), options: .atomic)
        return StoredImage(file: file, width: width, height: height)
    }

    func delete(file: String) {
        imageCache.removeObject(forKey: file as NSString)
        thumbCache.removeObject(forKey: "thumb-120-\(file)" as NSString)
        try? FileManager.default.removeItem(at: url(forFile: file))
    }

    func image(file: String) -> NSImage? {
        if let cached = imageCache.object(forKey: file as NSString) { return cached }
        guard let image = NSImage(contentsOf: url(forFile: file)) else { return nil }
        let rep = image.representations.first
        let cost = max(1, (rep?.pixelsWide ?? 0) * (rep?.pixelsHigh ?? 0) * 4)
        imageCache.setObject(image, forKey: file as NSString, cost: cost)
        return image
    }

    func thumbnail(file: String, maxPixel: Int) -> NSImage? {
        let key = "thumb-\(maxPixel)-\(file)" as NSString
        if let cached = thumbCache.object(forKey: key) { return cached }
        guard let source = CGImageSourceCreateWithURL(url(forFile: file) as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        thumbCache.setObject(image, forKey: key, cost: max(1, cg.width * cg.height * 4))
        return image
    }
}
