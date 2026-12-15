import AppKit

/// 只读获取"当前来源"（前台 App / 当前网页地址与标题），不触发模拟复制。
public enum PageContext {
    public static func current() -> SourceInfo {
        let front = NSWorkspace.shared.frontmostApplication
        if let bundleID = front?.bundleIdentifier,
           let ownBundleID = Bundle.main.bundleIdentifier,
           bundleID == ownBundleID {
            // 前台就是 ClipNest 自己，无法推断来源
            return SourceInfo(app: nil, url: nil, title: nil)
        }
        let snapshot = AXContext.read()
        var info = SourceInfo(app: snapshot.appName, url: snapshot.pageURL, title: snapshot.pageTitle)
        if info.app == nil {
            info.app = front?.localizedName
        }
        return info
    }
}
