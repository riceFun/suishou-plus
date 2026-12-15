import Foundation

public enum ItemType: String, Codable, CaseIterable, Identifiable, Sendable {
    case text
    case image
    case url

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .text: return "文案"
        case .image: return "图片"
        case .url: return "网址"
        }
    }

    public var symbolName: String {
        switch self {
        case .text: return "text.quote"
        case .image: return "photo"
        case .url: return "link"
        }
    }
}

public struct SourceInfo: Sendable, Equatable {
    public var app: String?
    public var url: String?
    public var title: String?

    public init(app: String? = nil, url: String? = nil, title: String? = nil) {
        self.app = app
        self.url = url
        self.title = title
    }

    public static let empty = SourceInfo()
}

public struct Item: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var type: ItemType
    public var content: String
    /// 富文本快照（HTML），有值时详情页可按原文排版显示；为空则只有纯文本。
    public var contentHTML: String?
    public var url: String?
    public var imageFile: String?
    public var imageWidth: Int?
    public var imageHeight: Int?
    public var sourceApp: String?
    public var sourceURL: String?
    public var sourceTitle: String?
    public var createdAt: Date
    /// 锁定后禁止删除（列表删除按钮置灰，所有删除入口提示先解锁）；不影响查看与编辑
    public var isLocked: Bool

    public init(
        id: UUID = UUID(),
        type: ItemType,
        content: String = "",
        contentHTML: String? = nil,
        url: String? = nil,
        imageFile: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        sourceApp: String? = nil,
        sourceURL: String? = nil,
        sourceTitle: String? = nil,
        createdAt: Date = Date(),
        isLocked: Bool = false
    ) {
        self.id = id
        self.type = type
        self.content = content
        self.contentHTML = contentHTML
        self.url = url
        self.imageFile = imageFile
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.sourceApp = sourceApp
        self.sourceURL = sourceURL
        self.sourceTitle = sourceTitle
        self.createdAt = createdAt
        self.isLocked = isLocked
    }
}

extension Item {
    public static let timeFormat = "yyyy/MM/dd HH:mm"

    public var timeText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = Self.timeFormat
        return formatter.string(from: createdAt)
    }

    /// 列表与详情里的主标题
    public var displayTitle: String {
        switch type {
        case .text:
            let lines = content.split(whereSeparator: \.isNewline)
            let first = lines.first.map(String.init) ?? content
            let trimmed = first.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? "（空文案）" : String(trimmed.prefix(120))
        case .url:
            if !content.isEmpty { return content }
            return url ?? "（未命名链接）"
        case .image:
            return content.isEmpty ? "图片" : content
        }
    }

    public var subtitle: String {
        switch type {
        case .text:
            return "\(content.count) 字"
        case .image:
            if let w = imageWidth, let h = imageHeight { return "\(w) × \(h)" }
            return "图片"
        case .url:
            return url ?? ""
        }
    }
}
