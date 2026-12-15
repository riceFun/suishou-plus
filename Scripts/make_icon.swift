import AppKit
import CoreGraphics
import Foundation

// 生成 AppIcon.iconset：
//   swift Scripts/make_icon.swift /tmp/AppIcon.iconset
//   iconutil -c icns /tmp/AppIcon.iconset -o Resources/AppIcon.icns
//
// Logo：暖米色圆角底 + 斜放的珊瑚色"便签卡片" + 两道墨色巢形弧线，寓意把内容收进巢里。

let dir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/AppIcon.iconset"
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

/// 一条 U 形巢弧：左端 → 底部 → 右端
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

func drawTwig(_ ctx: CGContext, from: CGPoint, to: CGPoint, width: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.setStrokeColor(color)
    ctx.setLineWidth(width)
    ctx.setLineCap(.round)
    ctx.move(to: from)
    ctx.addLine(to: to)
    ctx.strokePath()
    ctx.restoreGState()
}

func drawLogo(_ ctx: CGContext) {
    let ink = rgb(0.078, 0.149, 0.184)        // #14262F
    let inkSoft = rgb(0.184, 0.278, 0.322)    // #2E4752
    let cx: CGFloat = 512

    // 1. 背景：暖米色圆角方块
    let bgRect = CGRect(x: 48, y: 48, width: 928, height: 928)
    let bgPath = CGPath(roundedRect: bgRect, cornerWidth: 212, cornerHeight: 212, transform: nil)
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()
    if let grad = CGGradient(
        colorsSpace: colorSpace,
        colors: [rgb(0.953, 0.910, 0.835), rgb(0.996, 0.977, 0.941)] as CFArray,
        locations: [0, 1]
    ) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: 120, y: 80),
            end: CGPoint(x: 900, y: 960),
            options: []
        )
    }
    ctx.restoreGState()

    ctx.addPath(bgPath)
    ctx.setStrokeColor(rgb(0.078, 0.149, 0.184, 0.10))
    ctx.setLineWidth(8)
    ctx.strokePath()

    // 2. 巢边的细枝（在碗后面）
    drawTwig(ctx, from: CGPoint(x: 148, y: 604), to: CGPoint(x: 84, y: 668), width: 36, color: ink)
    drawTwig(ctx, from: CGPoint(x: 876, y: 604), to: CGPoint(x: 940, y: 668), width: 36, color: ink)

    // 3. 珊瑚色便签卡片（略微倾斜，带投影）
    let cardRect = CGRect(x: -162, y: -200, width: 324, height: 400)
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: 46, cornerHeight: 46, transform: nil)
    ctx.saveGState()
    ctx.translateBy(x: cx, y: 552)
    ctx.rotate(by: 7 * .pi / 180)
    ctx.setShadow(
        offset: CGSize(width: 0, height: -24),
        blur: 40,
        color: rgb(0.078, 0.149, 0.184, 0.30)
    )
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()
    if let grad = CGGradient(
        colorsSpace: colorSpace,
        colors: [rgb(1.0, 0.553, 0.365), rgb(0.945, 0.314, 0.176)] as CFArray,
        locations: [0, 1]
    ) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: -162, y: 200),
            end: CGPoint(x: 162, y: -200),
            options: []
        )
    }
    ctx.restoreGState()

    // 卡片上的两条"文字"白条
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.setFillColor(rgb(1, 0.975, 0.945, 0.95))
    ctx.addPath(CGPath(roundedRect: CGRect(x: -112, y: 92, width: 224, height: 36), cornerWidth: 18, cornerHeight: 18, transform: nil))
    ctx.fillPath()
    ctx.setFillColor(rgb(1, 0.975, 0.945, 0.78))
    ctx.addPath(CGPath(roundedRect: CGRect(x: -112, y: 30, width: 148, height: 32), cornerWidth: 16, cornerHeight: 16, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    // 卡片边缘高光
    ctx.addPath(cardPath)
    ctx.setStrokeColor(rgb(1, 1, 1, 0.28))
    ctx.setLineWidth(6)
    ctx.strokePath()
    ctx.restoreGState()

    // 4. 巢的前沿：两道弧
    func strokeBowl(half: CGFloat, yRim: CGFloat, yBottom: CGFloat, width: CGFloat, color: CGColor) {
        let path = bowlPath(cx: cx, half: half, yRim: yRim, yBottom: yBottom)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 22, color: rgb(0.078, 0.149, 0.184, 0.18))
        ctx.addPath(path)
        ctx.setStrokeColor(color)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }
    strokeBowl(half: 382, yRim: 604, yBottom: 232, width: 78, color: ink)
    strokeBowl(half: 292, yRim: 566, yBottom: 326, width: 58, color: inkSoft)
}

func render(px: Int) -> Data? {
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
    let scale = CGFloat(px) / 1024
    ctx.scaleBy(x: scale, y: scale)
    drawLogo(ctx)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for (name, px) in variants {
    if let data = render(px: px) {
        try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
}

if CommandLine.arguments.count > 2, let preview = render(px: 1024) {
    try preview.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
}

print("iconset written to \(dir)")
