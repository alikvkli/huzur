import Foundation

/// Dini günler ve hicri tarihler Türkiye'nin yerel takvim gününe göre gösterilir.
public struct ReligiousDaysCalendar: Sendable {
    public static let timeZone = TimeZone(identifier: "Europe/Istanbul")!

    public struct Entry: Sendable, Identifiable {
        public let item: DaysBundle.Item
        /// Sürmekte olan bir etkinlik için bugünün tarihi.
        public let visibleDate: CivilDate
        public let daysUntil: Int

        public var id: String { item.id }
        public var duration: Int { item.date.days(to: item.endDate ?? item.date) + 1 }

        public var remainingLabel: LocalizedStringResource {
            switch daysUntil {
            case 0: item.kind == .kandil ? "Bu gece" : "Bugün"
            case 1: "Yarın"
            default: "\(daysUntil) gün"
            }
        }

        public func upcomingText(copy: RemoteCopy) -> String {
            let name = item.name
            let key: LocalizedStringResource
            var arguments: [RemoteCopy.Argument] = [.text(name)]
            switch daysUntil {
            case 0 where duration > 1:
                let ordinal = item.date.days(to: visibleDate) + 1
                key = "\(name) · \(ordinal). gün"
                arguments.append(.integer(ordinal))
            case 0:
                key = item.kind == .kandil ? "Bu gece \(name)" : "Bugün \(name)"
            case 1:
                key = "Yarın \(name)"
            default:
                key = "\(name) · \(daysUntil) gün sonra"
                arguments.append(.integer(daysUntil))
            }
            return copy.string(key.key, arguments: arguments, default: String(localized: key))
        }
    }

    public let today: CivilDate
    public let entries: [Entry]
    private let hijriOffset: Int

    public init(days: DaysBundle?, ramadan: RamadanBundle?, now: Date, hijriOffset: Int = 0) {
        let today = CivilDate(now, timeZone: Self.timeZone)
        self.today = today
        self.hijriOffset = (-2...2).contains(hijriOffset) ? hijriOffset : 0

        let calendar = CivilDate.gregorian(Self.timeZone)
        let limit = CivilDate(calendar.date(byAdding: .month, value: 12, to: today.noon(in: Self.timeZone))!,
                              timeZone: Self.timeZone)
        let items = (days?.items ?? []) + (ramadan?.years.flatMap(Self.ramadanItems) ?? [])
        var byDateAndName: [CivilDate: [String: DaysBundle.Item]] = [:]
        for item in items {
            if let existing = byDateAndName[item.date]?[item.name] {
                byDateAndName[item.date]?[item.name] = DaysBundle.Item(
                    id: existing.id, name: existing.name, kind: existing.kind, date: existing.date,
                    endDate: max(existing.endDate ?? existing.date, item.endDate ?? item.date),
                    greetingCategory: existing.greetingCategory ?? item.greetingCategory
                )
            } else {
                byDateAndName[item.date, default: [:]][item.name] = item
            }
        }

        entries = byDateAndName.values.flatMap(\.values).compactMap { item in
            guard item.date < limit, (item.endDate ?? item.date) >= today else { return nil }
            let date = max(item.date, today)
            return Entry(item: item, visibleDate: date, daysUntil: today.days(to: date))
        }
        .sorted { ($0.visibleDate, $0.item.date, $0.item.name) < ($1.visibleDate, $1.item.date, $1.item.name) }
    }

    public var nearest: Entry? {
        guard let first = entries.first else { return nil }
        // Bugün aynı güne bir kandil ve başka bir gün denk gelirse akşamın hatırlatmasını göster.
        if first.daysUntil == 0, first.duration == 1 {
            return entries.prefix { $0.daysUntil == 0 }.first { $0.item.kind == .kandil } ?? first
        }
        return first
    }

    public func hijriDate(for day: CivilDate) -> String {
        let date = hijriComponents(for: day)
        return "\(date.day!) \(Self.hijriMonths[date.month! - 1]) \(date.year!)"
    }

    public func hijriDateLine(for entry: Entry) -> String {
        let start = entry.item.date
        guard let end = entry.item.endDate, start < end else { return hijriDate(for: start) }
        let first = hijriComponents(for: start)
        let last = hijriComponents(for: end)
        let range = if first.month == last.month, first.year == last.year {
            "\(first.day!)–\(hijriDate(for: end))"
        } else {
            "\(hijriDate(for: start)) – \(hijriDate(for: end))"
        }
        return "\(range) · \(entry.duration) gün"
    }

    private func hijriComponents(for day: CivilDate) -> DateComponents {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = Self.timeZone
        let date = day.adding(days: hijriOffset).noon(in: Self.timeZone)
        return hijri.dateComponents([.day, .month, .year], from: date)
    }

    private static let hijriMonths = [
        "Muharrem", "Safer", "Rebiülevvel", "Rebiülahir", "Cemaziyelevvel", "Cemaziyelahir",
        "Recep", "Şaban", "Ramazan", "Şevval", "Zilkade", "Zilhicce",
    ]

    private static func ramadanItems(_ year: RamadanBundle.Year) -> [DaysBundle.Item] {
        var items = [DaysBundle.Item(id: "ramadan-\(year.hijriYear)-start", name: "Ramazan Başlangıcı",
                                     kind: .gun, date: year.start, greetingCategory: "ramazan")]
        for (date, key) in year.specialDays {
            let id = "ramadan-\(year.hijriYear)-\(key.rawValue)-\(date)"
            switch key {
            case .kadir:
                items.append(.init(id: id, name: "Kadir Gecesi", kind: .kandil, date: date, greetingCategory: "kandil"))
            case .arife:
                items.append(.init(id: id, name: "Ramazan Bayramı Arifesi", kind: .gun, date: date, greetingCategory: "bayram"))
            case .bayram:
                items.append(.init(id: id, name: "Ramazan Bayramı", kind: .bayram, date: date,
                                   endDate: date.adding(days: 2), greetingCategory: "bayram"))
            }
        }
        return items
    }
}
