import Foundation

public struct DayGroup: Identifiable, Sendable {
    public let day: Date
    public let items: [Item]

    public var id: Date { day }

    public init(day: Date, items: [Item]) {
        self.day = day
        self.items = items
    }
}

public enum ItemGrouping {
    /// 按自然日分组（日期二级排序）：组按日期由近到远，组内按保存时间由近到远。
    public static func byDay(_ items: [Item], calendar: Calendar = .current) -> [DayGroup] {
        var buckets: [Date: [Item]] = [:]
        for item in items {
            let day = calendar.startOfDay(for: item.createdAt)
            buckets[day, default: []].append(item)
        }
        return buckets.keys.sorted(by: >).map { day in
            let dayItems = (buckets[day] ?? []).sorted { $0.createdAt > $1.createdAt }
            return DayGroup(day: day, items: dayItems)
        }
    }
}
