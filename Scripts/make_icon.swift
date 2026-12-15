import AppKit
import CoreGraphics
import Foundation

// 生成 AppIcon.iconset、Logo 预览图与透明底的 LogoMark：
//   swift Scripts/make_icon.swift /tmp/AppIcon.iconset Resources/logo-1024.png Resources/LogoMark.png
//   iconutil -c icns /tmp/AppIcon.iconset -o Resources/AppIcon.icns
//
// 简约版 Logo：暖米色底 + 一道墨色巢弧 + 斜放的珊瑚色便签卡（两条白色文字条）。
// LogoMark.png 是与图标完全相同的图形、透明底，用于 App 内（悬浮按钮等）。

let dir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/AppIcon.iconset"
let logoPreviewPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : nil
let markPath = CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : nil
try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

let variants: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]

let colorSpace = CGColorSpaceCreateDeviceRGB()

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r, g, b, a])!
}

let ink = rgb(0.078, 0.149, 0.184)          // #14262F
let coralLight = rgb(1.0, 0.533, 0.345)     // #FF8858
let coralDark = rgb(0.941, 0.290, 0.153)    // #F04A27
let creamDark = rgb(0.957, 0.918, 0.839)    // #F4EAD6
let creamLight = rgb(0.992, 0.973, 0.937)   // #FDF8EF

/// U 形巢弧：左端 → 底部 → 右端
func bowlPath(cx: CGFloat, half: CGFloat, yRim: CGFloat, yBottom: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let drop = yRim - yBottom
    path.move(to: CGPoint(x: cx - half, y: yRim))
    path.addCurve(
        to: CGPoint(x: cx, y: yBottom),
        control1: CGPoint(x: cx - half, y: yRim - drop * 0.58),
        control2: CGPoint(x: cx - half * 0.56, y: yBottom)
    )
    path.addCurve(
        to: CGPoint(x: cx + half, y: yRim),
        control1: CGPoint(x: cx + half * 0.56, y: yBottom),
        control2: CGPoint(x: cx + half, y: yRim - drop * 0.58)
    )
    return path
}

func drawLogo(_ ctx: CGContext, background: Bool) {
    if background {
        let bgRect = CGRect(x: 48, y: 48, width: 928, height: 928)
        let bgPath = CGPath(roundedRect: bgRect, cornerWidth: 212, cornerHeight: 212, transform: nil)
        ctx.saveGState()
        ctx.addPath(bgPath)
        ctx.clip()
        if let grad = CGGradient(
            colorsSpace: colorSpace,
            colors: [creamDark, creamLight] as CFArray,
            locations: [0, 1]
        ) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: 150, y: 80),
                end: CGPoint(x: 880, y: 960),
                options: []
            )
        }
        ctx.restoreGState()
    }

    // 便签卡（珊瑚色渐变，略微倾斜）
    let cardRect = CGRect(x: -160, y: -180, width: 320, height: 360)
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: 64, cornerHeight: 64, transform: nil)
    ctx.saveGState()
    ctx.translateBy(x: 512, y: 540)
    ctx.rotate(by: 5 * .pi / 180)
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()
    if let grad = CGGradient(
        colorsSpace: colorSpace,
        colors: [coralLight, coralDark] as CFArray,
        locations: [0, 1]
    ) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: -160, y: 180),
            end: CGPoint(x: 160, y: -180),
            options: []
        )
    }
    ctx.restoreGState()

    // 两条文字条
    ctx.setFillColor(rgb(1, 0.98, 0.955, 0.96))
    ctx.addPath(CGPath(roundedRect: CGRect(x: -104, y: 62, width: 208, height: 44), cornerWidth: 22, cornerHeight: 22, transform: nil))
    ctx.fillPath()
    ctx.setFillColor(rgb(1, 0.98, 0.955, 0.80))
    ctx.addPath(CGPath(roundedRect: CGRect(x: -104, y: -2, width: 98, height: 40), cornerWidth: 20, cornerHeight: 20, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    // 巢弧（压在卡片下部前方）
    ctx.saveGState()
    ctx.addPath(bowlPath(cx: 512, half: 356, yRim: 620, yBottom: 330))
    ctx.setStrokeColor(ink)
    ctx.setLineWidth(96)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()
}

func render(px: Int, background: Bool) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }
    guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    let ctx = context.cgContext
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    ctx.clear(CGRect(x: 0, y: 0, width: px, height: px))
    let scale = CGFloat(px) / 1024
    ctx.scaleBy(x: scale, y: scale)
    drawLogo(ctx, background: background)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for (name, px) in variants {
    if let data = render(px: px, background: true) {
        try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
}
if let logoPreviewPath, let preview = render(px: 1024, background: true) {
    try preview.write(to: URL(fileURLWithPath: logoPreviewPath))
}
if let markPath, let mark = render(px: 1024, background: false) {
    try mark.write(to: URL(fileURLWithPath: markPath))
}
print("iconset written to \(dir)")
