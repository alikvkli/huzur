import Foundation

/// Platformdan bağımsız planlanmış bildirim. App katmanı bunu `UNNotificationRequest`'e çevirir.
public struct PlannedNotification: Sendable, Hashable, Identifiable {
    public enum Kind: String, Sendable, Hashable {
        case prayer, sahur, reminder, kerahat, ayet, hadis, religiousDay, fasting, hatim, fallback

        /// Aynı anda düşen bildirimlerde öncelik (küçük = önemli). (FR-023, RM-FR-033, KO-FR-033)
        /// vakit (İmsak/İftar dahil) > sahur hatırlatması > ön hatırlatma > kerahat > ayet/hadis/dini gün/kişisel > yedek.
        public var priority: Int {
            switch self {
            case .prayer: 0
            case .sahur: 1
            case .reminder: 2
            case .kerahat: 3
            case .ayet, .hadis, .religiousDay, .fasting, .hatim: 4
            case .fallback: 5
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

/// Planlayıcıya öncelik sırasıyla geçirilen kişisel hatırlatma girişi. (KO-FR-033)
public struct PersonalReminder: Sendable, Hashable {
    public let id: String
    public let kind: PlannedNotification.Kind
    public let fireDate: Date
    public let title: String
    public let body: String

    public init(id: String, kind: PlannedNotification.Kind, fireDate: Date, title: String, body: String) {
        self.id = id
        self.kind = kind
        self.fireDate = fireDate
        self.title = title
        self.body = body
    }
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

    /// - Parameters:
    ///   - ramadanPeriods: Ramazan dönemleri (gömülü ya da App'in senkron olarak geçirdiği birleşik kayıtlar).
    ///   - ramadanEnabled: `false` ise Ramazan bildirimleri planlanmaz (özellik kapalı).
    ///   - copy: Ramazan metinlerinin onay kapısı.
    ///   Planlayıcı uzak yapılandırmayı bilmez; değerleri çağıran verir (RC-FR-024).
    public func plan(
        now: Date,
        settings: UserSettings,
        content: DailyContentSelector?,
        ramadanPeriods: [RamadanPeriod] = [],
        ramadanEnabled: Bool = true,
        copy: RamadanCopy = .shipped,
        kerahat: KerahatCalculator? = nil,
        religiousDays: ReligiousDaysCalendar? = nil,
        religiousDaysCopy: ReligiousDaysCopy = .shipped,
        personalReminders: [PersonalReminder] = []
    ) -> [PlannedNotification] {
        let schedule = settings.schedule()
        let tz = schedule?.calculator.timeZone ?? ReligiousDaysCalendar.timeZone
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let yesterday = cal.date(byAdding: DateComponents(day: -1, hour: 12), to: cal.startOfDay(for: now))!
        let mode = RamadanMode(settings: settings, bundled: ramadanPeriods)
        return plan(
            now: now,
            days: schedule?.days(from: yesterday, count: horizonDays + 1) ?? [],
            settings: settings,
            timeZone: tz,
            content: { kind, date in content?.item(kind, on: date) },
            ramadan: { day in ramadanEnabled ? mode.dayNumber(on: day, timeZone: tz) : nil },
            copy: copy,
            kerahat: kerahat,
            religiousDays: religiousDays,
            religiousDaysCopy: religiousDaysCopy,
            personalReminders: personalReminders
        )
    }

    /// Test edilebilir çekirdek.
    public func plan(
        now: Date,
        days: [DayPrayerTimes],
        settings: UserSettings,
        timeZone: TimeZone,
        content: (DailyItem.Kind, Date) -> DailyItem?,
        ramadan: (Date) -> Int? = { _ in nil },
        copy: RamadanCopy = .shipped,
        kerahat: KerahatCalculator? = nil,
        religiousDays: ReligiousDaysCalendar? = nil,
        religiousDaysCopy: ReligiousDaysCopy = .shipped,
        personalReminders: [PersonalReminder] = []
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
            // RM-FR-034: Ramazan metni her bildirimin kendi gününe göre seçilir.
            let isRamadanDay = ramadan(day.day) != nil
            if isRamadanDay, settings.sahurReminderMinutes > 0 {
                // RM-FR-032, RM-FR-035: sahur hatırlatması İmsak bildiriminden bağımsızdır.
                let imsak = day[.imsak]
                let text = copy.sahurReminder(minutes: settings.sahurReminderMinutes, clock: time.string(from: imsak))
                candidates.append(PlannedNotification(
                    id: "sahur-\(key)",
                    kind: .sahur,
                    fireDate: imsak.addingTimeInterval(-Double(settings.sahurReminderMinutes) * 60),
                    title: text.title,
                    body: text.body,
                    sound: .system,
                    isTimeSensitive: true,
                    prayer: .imsak
                ))
            }
            for (prayer, date) in day.ordered {
                let pref = settings.preference(for: prayer)
                guard pref.enabled else { continue }
                let clock = time.string(from: date)
                let place = if let locationName { "\(locationName) · \(clock)" } else { clock }
                var title = prayer == .gunes ? PanelText.string("Güneş doğdu") : PanelText.string("\(prayer.displayName) vakti", arguments: [.text("\(prayer.displayName)")])
                var body = prayer == .gunes ? PanelText.string("\(place) · Kerahat vakti başladı.", arguments: [.text("\(place)")]) : place
                if isRamadanDay, prayer == .aksam {
                    (title, body) = copy.iftarNotification(place: place)
                } else if isRamadanDay, prayer == .imsak {
                    (title, body) = copy.imsakNotification(place: place, clock: clock)
                }
                candidates.append(PlannedNotification(
                    id: "prayer-\(prayer.rawValue)-\(key)",
                    kind: .prayer,
                    fireDate: date,
                    title: title,
                    body: body,
                    sound: pref.sound,
                    isTimeSensitive: true,
                    prayer: prayer
                ))
                if pref.reminderMinutes > 0 {
                    candidates.append(PlannedNotification(
                        id: "reminder-\(prayer.rawValue)-\(key)",
                        kind: .reminder,
                        fireDate: date.addingTimeInterval(-Double(pref.reminderMinutes) * 60),
                        title: PanelText.string("\(prayer.displayName) vaktine \(pref.reminderMinutes) dakika kaldı", arguments: [.text("\(prayer.displayName)"), .integer(pref.reminderMinutes)]),
                        body: place,
                        sound: pref.sound == .silent ? .silent : .system,
                        isTimeSensitive: true,
                        prayer: prayer
                    ))
                }
            }
            // Kerahat: çağıran yalnızca bayrak açıkken hesaplayıcı verir; ayar da açık olmalı.
            if let kerahat, settings.kerahatNotificationsEnabled {
                for interval in kerahat.intervals(for: day) {
                    // Güneş doğuşu bildirimi zaten "Kerahat vakti başladı" der; çift bildirim yok.
                    if interval.kind == .afterSunrise, settings.preference(for: .gunes).enabled { continue }
                    let minutes = max(1, Int((interval.end.timeIntervalSince(interval.start) / 60).rounded()))
                    candidates.append(PlannedNotification(
                        id: "kerahat-\(interval.kind.rawValue)-\(key)",
                        kind: .kerahat,
                        fireDate: interval.start,
                        title: PanelText.string("Kerahat vakti"),
                        body: PanelText.string("Yaklaşık \(minutes) dakika sürer.", arguments: [.integer(minutes)]),
                        sound: .system,
                        isTimeSensitive: false,
                        prayer: nil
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
        var selected = Array(candidates
            .filter { $0.fireDate > now }
            .sorted { ($0.fireDate, $0.kind.priority) < ($1.fireDate, $1.kind.priority) }
            .prefix(budget - 1))

        let last = selected.last
        let hasFallback = last != nil
        if settings.religiousDaysNotificationsEnabled, let religiousDays {
            let reminders = Self.religiousDayReminders(religiousDays, after: now, limit: 3, copy: religiousDaysCopy)
            insertOutOfHorizon(reminders, into: &selected, reservingFallback: hasFallback)
        }
        if !personalReminders.isEmpty {
            let reminders = personalReminders
                .filter { $0.fireDate > now }
                .map { item in
                    PlannedNotification(
                        id: item.id,
                        kind: item.kind,
                        fireDate: item.fireDate,
                        title: item.title,
                        body: item.body,
                        sound: .system,
                        isTimeSensitive: false,
                        prayer: nil
                    )
                }
            insertOutOfHorizon(reminders, into: &selected, reservingFallback: hasFallback)
        }

        guard let last else { return selected }
        // FR-022: plan biterken kullanıcıyı uyaran yedek bildirim.
        let fallback = PlannedNotification(
            id: "fallback",
            kind: .fallback,
            fireDate: last.fireDate.addingTimeInterval(60),
            title: PanelText.string("Bildirimler yakında duracak"),
            body: PanelText.string("Namaz bildirimlerinin sürmesi için Vakit'i bir kez açın."),
            sound: .system,
            isTimeSensitive: true,
            prayer: nil
        )
        let fallbackIndex = selected.firstIndex { $0.fireDate > fallback.fireDate } ?? selected.endIndex
        selected.insert(fallback, at: fallbackIndex)
        return selected
    }

    /// Korunan bildirimlere dokunmadan, boş bütçe ya da en geç tarihli ayet/hadis pahasına hatırlatma ekler. (KO-FR-033)
    private func insertOutOfHorizon(
        _ reminders: [PlannedNotification],
        into selected: inout [PlannedNotification],
        reservingFallback: Bool
    ) {
        guard !reminders.isEmpty else { return }
        let fallbackSlots = reservingFallback ? 1 : 0
        let protectedCount = selected.count { $0.kind != .ayet && $0.kind != .hadis }
        let available = max(0, budget - protectedCount - fallbackSlots)
        let accepted = Array(reminders.prefix(available))
        guard !accepted.isEmpty else { return }
        var extra = max(0, selected.count + accepted.count + fallbackSlots - budget)
        for index in selected.indices.reversed() where extra > 0 {
            if selected[index].kind == .ayet || selected[index].kind == .hadis {
                selected.remove(at: index)
                extra -= 1
            }
        }
        selected.append(contentsOf: accepted)
        selected.sort { ($0.fireDate, $0.kind.priority) < ($1.fireDate, $1.kind.priority) }
    }

    private static func religiousDayReminders(
        _ calendar: ReligiousDaysCalendar, after now: Date, limit: Int, copy: ReligiousDaysCopy
    ) -> [PlannedNotification] {
        guard limit > 0 else { return [] }
        let gregorian = CivilDate.gregorian(ReligiousDaysCalendar.timeZone)
        var reminders: [PlannedNotification] = []
        for entry in calendar.entries where entry.item.date >= calendar.today {
            let day = entry.item.date
            let fireDate = gregorian.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 9))!
            guard fireDate > now else { continue }
            reminders.append(PlannedNotification(
                id: "religious-day-\(day)-\(entry.id)",
                kind: .religiousDay,
                fireDate: fireDate,
                title: copy.notificationTitle,
                body: copy.notificationBody(for: entry),
                sound: .system,
                isTimeSensitive: false,
                prayer: nil
            ))
            if reminders.count == limit { break }
        }
        return reminders
    }
}
