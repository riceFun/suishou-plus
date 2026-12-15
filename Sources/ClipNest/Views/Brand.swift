import SwiftUI
import AppKit

/// 与 Logo 一致的主题色板：珊瑚色（便签卡）+ 墨色（巢弧）+ 暖米色（底）。
enum Brand {
    /// 主强调色（取自 Logo 便签卡）
    static let coral = Color(red: 0.949, green: 0.333, blue: 0.184)       // #F2552F
    static let coralSoft = Color(red: 1.0, green: 0.533, blue: 0.345)     // #FF8858

    static let creamDark = Color(red: 0.957, green: 0.918, blue: 0.839)   // #F4EAD6
    static let creamLight = Color(red: 0.992, green: 0.973, blue: 0.937)  // #FDF8EF

    /// 顶栏底色：浅色模式暖米色，深色模式沉稳墨色
    static let barBackground = Color(nsColor: NSColor(name: nil) { appearance in
        switch appearance.bestMatch(from: [.darkAqua, .aqua]) {
        case .darkAqua:
            return NSColor(calibratedRed: 0.106, green: 0.137, blue: 0.157, alpha: 1)
        default:
            return NSColor(calibratedRed: 0.984, green: 0.961, blue: 0.918, alpha: 1) // #FBF5EA
        }
    })

    /// 图片类图标用的青灰
    static let teal = Color(nsColor: NSColor(name: nil) { appearance in
        switch appearance.bestMatch(from: [.darkAqua, .aqua]) {
        case .darkAqua:
            return NSColor(calibratedRed: 0.49, green: 0.76, blue: 0.80, alpha: 1)
        default:
            return NSColor(calibratedRed: 0.16, green: 0.42, blue: 0.48, alpha: 1)
        }
    })

    /// 网址类图标：浅色用墨色，深色用浅灰蓝
    static let ink = Color(nsColor: NSColor(name: nil) { appearance in
        switch appearance.bestMatch(from: [.darkAqua, .aqua]) {
        case .darkAqua:
            return NSColor(calibratedRed: 0.78, green: 0.85, blue: 0.89, alpha: 1)
        default:
            return NSColor(calibratedRed: 0.078, green: 0.149, blue: 0.184, alpha: 1)
        }
    })

    /// 与 App 图标一致的透明底 Logo 图形（构建时拷贝到 App 的 Resources/LogoMark.png）
    static let logoMark: NSImage? = {
        if let url = Bundle.main.url(forResource: "LogoMark", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            return image
        }
        return nil
    }()
}
