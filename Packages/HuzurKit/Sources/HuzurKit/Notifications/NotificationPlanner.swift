import Foundation

/// Platformdan bağımsız planlanmış bildirim. App katmanı bunu `UNNotificationRequest`'e çevirir.
public struct PlannedNotification: Sendable, Hashable, Identifiable {
    public enum Kind: String, Sendable, Hashable {
        case prayer, reminder, ayet, hadis, fallback

        /// Aynı anda düşen bildirimlerde öncelik (küçük = önemli). (FR-023)
        var priority: Int {
            switch self {
            case .prayer: 0
            case .reminder: 1
            case .ayet, .hadis: 2
            case .fallback: 3
            }
        }
    }

    public let id: String
    public let kind: Kind
    public let fireDate: Date
    public let title: String
    public let body: String
    public let sound: NotificationSound
    /// FR-025: vakit bildirimleri Odak modunu delebilsin.
    public let isTimeSensitive: Bool
    public let prayer: Prayer?
}

/// iOS'un 64 bekleyen bildirim sınırını yöneten planlayıcı. (FR-020…FR-023)
public struct NotificationPlanner: Sendable {
    /// iOS uygulama başına bekleyen yerel bildirim sınırı.
    public static let systemLimit = 64

    public var budget: Int
    public var horizonDays: Int

    public init(budget: Int = NotificationPlanner.systemLimit, horizonDays: Int = 14) {
        precondition(budget >= 1)
        self.budget = min(budget, Self.systemLimit)
        self.horizonDays = horizonDays
    }

    public func plan(
        now: Date,
        settings: UserSettings,
        content: DailyContentSelector?
    ) -> [PlannedNotification] {
        guard let schedule = settings.schedule() else { return [] }
        let tz = schedule.calculator.timeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let yesterday = cal.date(byAdding: DateComponents(day: -1, hour: 12), to: cal.startOfDay(for: now))!
        return plan(
            now: now,
            days: schedule.days(from: yesterday, count: horizonDays + 1),
            settings: settings,
            timeZone: tz,
            content: { kind, date in content?.item(kind, on: date) }
        )
    }

    /// Test edilebilir çekirdek.
    public func plan(
        now: Date,
        days: [DayPrayerTimes],
        settings: UserSettings,
        timeZone: TimeZone,
        content: (DailyItem.Kind, Date) -> DailyItem?
    ) -> [PlannedNotification] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let posix = Locale(identifier: "en_US_POSIX")
        let time = DateFormatter()
        time.locale = posix
        time.calendar = calendar
        time.dateFormat = "HH:mm"
        time.timeZone = timeZone
        let dayKey = DateFormatter()
        dayKey.locale = posix
        dayKey.calendar = calendar
        dayKey.dateFormat = "yyyyMMdd"
        dayKey.timeZone = timeZone

        let trimmedLocationName = settings.location?.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let locationName = (trimmedLocationName?.isEmpty == false) ? trimmedLocationName : nil

        var candidates: [PlannedNotification] = []
        for day in days {
            let key = dayKey.string(from: day.day)
            for (prayer, date) in day.ordered {
                let pref = settings.preference(for: prayer)
                guard pref.enabled else { continue }
                let clock = time.string(from: date)
                let place = if let locationName { "\(locationName) · \(clock)" } else { clock }
                candidates.append(PlannedNotification(
                    id: "prayer-\(prayer.rawValue)-\(key)",
                    kind: .prayer,
                    fireDate: date,
                    title: prayer == .gunes ? "Güneş doğdu" : "\(prayer.displayName) vakti",
                    body: prayer == .gunes ? "\(place) · Kerahat vakti başladı." : place,
                    sound: pref.sound,
                    isTimeSensitive: true,
                    prayer: prayer
                ))
                if pref.reminderMinutes > 0 {
                    candidates.append(PlannedNotification(
                        id: "reminder-\(prayer.rawValue)-\(key)",
                        kind: .reminder,
                        fireDate: date.addingTimeInterval(-Double(pref.reminderMinutes) * 60),
                        title: "\(prayer.displayName) vaktine \(pref.reminderMinutes) dakika kaldı",
                        body: place,
                        sound: pref.sound == .silent ? .silent : .system,
                        isTimeSensitive: true,
                        prayer: prayer
                    ))
                }
            }
            for (kind, enabled, tod) in [
                (DailyItem.Kind.ayet, settings.verseEnabled, settings.verseTime),
                (DailyItem.Kind.hadis, settings.hadithEnabled, settings.hadithTime),
            ] where enabled {
                guard let fire = calendar.date(bySettingHour: tod.hour, minute: tod.minute, second: 0, of: day.day),
                      let item = content(kind, fire) else { continue }
                candidates.append(PlannedNotification(
                    id: "\(kind.rawValue)-\(key)",
                    kind: kind == .ayet ? .ayet : .hadis,
                    fireDate: fire,
                    title: item.title,
                    body: "\(item.text)\n— \(item.reference)",
                    sound: .system,
                    isTimeSensitive: false,
                    prayer: nil
                ))
            }
        }

        // FR-023: tarih önceliği, eşitlikte tür önceliği.
        let selected = candidates
            .filter { $0.fireDate > now }
            .sorted { ($0.fireDate, $0.kind.priority) < ($1.fireDate, $1.kind.priority) }
            .prefix(budget - 1)

        guard let last = selected.last else { return [] }
        // FR-022: plan biterken kullanıcıyı uyaran yedek bildirim.
        let fallback = PlannedNotification(
            id: "fallback",
            kind: .fallback,
            fireDate: last.fireDate.addingTimeInterval(60),
            title: "Bildirimler yakında duracak",
            body: "Vakit bildirimlerinin sürmesi için Huzur'u bir kez açın.",
            sound: .system,
            isTimeSensitive: true,
            prayer: nil
        )
        return Array(selected) + [fallback]
    }
}
