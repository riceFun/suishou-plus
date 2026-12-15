import AppKit
import Foundation

// 生成 AppIcon.iconset 目录，随后用 iconutil 打包成 .icns：
//   swift Scripts/make_icon.swift /tmp/AppIcon.iconset
//   iconutil -c icns /tmp/AppIcon.iconset -o Resources/AppIcon.icns

let dir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/AppIcon.iconset"
try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

let variants: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]

func tinted(_ symbol: NSImage, color: NSColor) -> NSImage {
    let image = NSImage(size: symbol.size)
    image.lockFocus()
    symbol.draw(in: NSRect(origin: .zero, size: symbol.size))
    color.set()
    NSRect(origin: .zero, size: symbol.size).fill(using: .sourceAtop)
    image.unlockFocus()
    return image
}

for (name, px) in variants {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else { continue }
    let size = CGFloat(px)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let inset = size * 0.08
    let rect = NSRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let path = NSBezierPath(roundedRect: rect, xRadius: size * 0.21, yRadius: size * 0.21)
    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.20, green: 0.66, blue: 0.64, alpha: 1),
        NSColor(calibratedRed: 0.09, green: 0.33, blue: 0.58, alpha: 1),
    ])
    gradient?.draw(in: path, angle: -70)

    let config = NSImage.SymbolConfiguration(pointSize: size * 0.42, weight: .semibold)
    if let symbol = NSImage(systemSymbolName: "tray.and.arrow.down.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let white = tinted(symbol, color: .white)
        let s = white.size
        white.draw(in: NSRect(x: (size - s.width) / 2, y: (size - s.height) / 2, width: s.width, height: s.height))
    }

    NSGraphicsContext.restoreGraphicsState()

    if let png = rep.representation(using: .png, properties: [:]) {
        try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
}
print("iconset written to \(dir)")
