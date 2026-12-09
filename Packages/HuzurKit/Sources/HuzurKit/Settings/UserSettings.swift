import Foundation

public struct SavedLocation: Codable, Sendable, Hashable {
    public var name: String
    public var coordinates: Coordinates
    public var timeZoneIdentifier: String
    /// Şehir listeden seçildiyse plaka kodu; cihaz konumunda `nil`. Uzak şehir düzeltmesi yalnızca
    /// plaka kodu olan konuma uygulanır (RC-FR-036). Eski kayıtlarda alan yoktur ve `nil` açılır.
    public var plateCode: Int?

    public init(name: String, coordinates: Coordinates, timeZoneIdentifier: String, plateCode: Int? = nil) {
        self.name = name
        self.coordinates = coordinates
        self.timeZoneIdentifier = timeZoneIdentifier
        self.plateCode = plateCode
    }

    private enum CodingKeys: String, CodingKey { case name, coordinates, timeZoneIdentifier, plateCode }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        coordinates = try c.decode(Coordinates.self, forKey: .coordinates)
        timeZoneIdentifier = try c.decode(String.self, forKey: .timeZoneIdentifier)
        // Geriye uyumluluk: eski kayıtta yok; bozuk değer de konumu düşürmez.
        plateCode = (try? c.decodeIfPresent(Int.self, forKey: .plateCode)) ?? nil
    }

    public var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .current }
}

public enum NotificationSound: String, Codable, CaseIterable, Sendable {
    case adhan, system, silent

    public var displayName: String {
        switch self {
        case .adhan: PanelText.string("Ezan (kısa)")
        case .system: PanelText.string("Sistem sesi")
        case .silent: PanelText.string("Sessiz")
        }
    }
}

/// Vakit başına bildirim tercihi. (FR-021)
public struct PrayerPreference: Codable, Sendable, Hashable {
    public var enabled: Bool
    /// 0 = ön hatırlatma kapalı.
    public var reminderMinutes: Int
    public var sound: NotificationSound

    public static let reminderOptions = [0, 5, 10, 15, 30, 45]

    public init(enabled: Bool = true, reminderMinutes: Int = 0, sound: NotificationSound = .adhan) {
        self.enabled = enabled
        self.reminderMinutes = reminderMinutes
        self.sound = sound
    }
}

public struct TimeOfDay: Codable, Sendable, Hashable {
    public var hour: Int
    public var minute: Int
    public init(hour: Int, minute: Int) { self.hour = hour; self.minute = minute }
}

/// Kalıcı kullanıcı ayarları. Yeni alanlar eklendiğinde eski veriler varsayılanla açılır.
public struct UserSettings: Codable, Sendable, Hashable {
    public var location: SavedLocation?
    private var storedMethod: CalculationMethod?
    public var method: CalculationMethod {
        get { storedMethod ?? (calc ?? CalcBundle.bundled)?.defaults.method ?? .diyanet }
        set { storedMethod = newValue }
    }
    private var storedAsrMethod: AsrMethod?
    public var asrMethod: AsrMethod {
        get { storedAsrMethod ?? (calc ?? CalcBundle.bundled)?.defaults.asr ?? .standard }
        set { storedAsrMethod = newValue }
    }
    public var adjustments: [Prayer: Int] = [:]
    public var prayerPreferences: [Prayer: PrayerPreference] = Dictionary(
        uniqueKeysWithValues: Prayer.allCases.map { ($0, PrayerPreference(enabled: $0.isObligatoryPrayer)) }
    )
    public var verseEnabled = true
    private var storedVerseTime: TimeOfDay?
    public var verseTime: TimeOfDay {
        get { storedVerseTime ?? (calc ?? CalcBundle.bundled)?.defaults.verseTime ?? TimeOfDay(hour: 8, minute: 0) }
        set { storedVerseTime = newValue }
    }
    public var hadithEnabled = true
    private var storedHadithTime: TimeOfDay?
    public var hadithTime: TimeOfDay {
        get { storedHadithTime ?? (calc ?? CalcBundle.bundled)?.defaults.hadithTime ?? TimeOfDay(hour: 20, minute: 0) }
        set { storedHadithTime = newValue }
    }
    public var liveActivityEnabled = false
    public var contentSeed = Int.random(in: 0..<10_000)
    public var onboardingCompleted = false

    // MARK: Ramazan (RM-FR-003, RM-FR-005, RM-FR-032, RM-FR-036)

    /// Ramazan modu açık mı? Kapatma yalnızca `ramadanModeDisabledYear` yılı için geçerlidir.
    public var ramadanModeEnabled = true
    /// Kullanıcının modu kapattığı hicri yıl; sonraki yıl mod yeniden açılır.
    public var ramadanModeDisabledYear: Int?
    /// Hicri yıl → başlangıç kaydırması (−1…+1 gün). Yalnızca o yılın Ramazan'ı için geçerlidir.
    public var ramadanOffset: [Int: Int] = [:]
    /// Sahur hatırlatması İmsak'tan kaç dakika önce; 0 = kapalı.
    public var sahurReminderMinutes = 0
    /// İlk Ramazan gününde sahur sorusu bir kez gösterildi mi?
    public var sahurPromptShown = false
    /// Kerahat başlangıçları için yerel bildirim (varsayılan kapalı; `flags.kerahat` da açık olmalı).
    public var kerahatNotificationsEnabled = false

    public static let sahurReminderOptions = [0, 30, 45, 60, 90]

    public var calc: CalcBundle?

    public init() {}

    public func preference(for prayer: Prayer) -> PrayerPreference {
        prayerPreferences[prayer] ?? PrayerPreference(enabled: prayer.isObligatoryPrayer)
    }

    public func calculator() -> PrayerTimeCalculator? {
        guard let location else { return nil }
        return PrayerTimeCalculator(
            coordinates: location.coordinates,
            parameters: (calc ?? CalcBundle.bundled)?.parameters(for: method) ?? method.parameters,
            asrMethod: asrMethod,
            adjustments: adjustments.mapValues { max(-30, min(30, $0)) },
            timeZone: location.timeZone
        )
    }

    public func schedule() -> PrayerSchedule? { calculator().map(PrayerSchedule.init) }

    // MARK: Codable — eksik alanlar için varsayılan

    private enum CodingKeys: String, CodingKey {
        case storedMethod = "method"
        case storedAsrMethod = "asrMethod"
        case storedVerseTime = "verseTime"
        case storedHadithTime = "hadithTime"
        case location, adjustments, prayerPreferences, verseEnabled
        case hadithEnabled, liveActivityEnabled, contentSeed, onboardingCompleted
        case ramadanModeEnabled, ramadanModeDisabledYear, ramadanOffset, sahurReminderMinutes, sahurPromptShown, kerahatNotificationsEnabled
    }

    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        location = try c.decodeIfPresent(SavedLocation.self, forKey: .location)
        storedMethod = try c.decodeIfPresent(CalculationMethod.self, forKey: .storedMethod)
        storedAsrMethod = try c.decodeIfPresent(AsrMethod.self, forKey: .storedAsrMethod)
        adjustments = try c.decodeIfPresent([Prayer: Int].self, forKey: .adjustments) ?? adjustments
        prayerPreferences = try c.decodeIfPresent([Prayer: PrayerPreference].self, forKey: .prayerPreferences) ?? prayerPreferences
        verseEnabled = try c.decodeIfPresent(Bool.self, forKey: .verseEnabled) ?? verseEnabled
        storedVerseTime = try c.decodeIfPresent(TimeOfDay.self, forKey: .storedVerseTime)
        hadithEnabled = try c.decodeIfPresent(Bool.self, forKey: .hadithEnabled) ?? hadithEnabled
        storedHadithTime = try c.decodeIfPresent(TimeOfDay.self, forKey: .storedHadithTime)
        liveActivityEnabled = try c.decodeIfPresent(Bool.self, forKey: .liveActivityEnabled) ?? liveActivityEnabled
        contentSeed = try c.decodeIfPresent(Int.self, forKey: .contentSeed) ?? contentSeed
        onboardingCompleted = try c.decodeIfPresent(Bool.self, forKey: .onboardingCompleted) ?? onboardingCompleted
        ramadanModeEnabled = try c.decodeIfPresent(Bool.self, forKey: .ramadanModeEnabled) ?? ramadanModeEnabled
        ramadanModeDisabledYear = try c.decodeIfPresent(Int.self, forKey: .ramadanModeDisabledYear)
        ramadanOffset = try c.decodeIfPresent([Int: Int].self, forKey: .ramadanOffset) ?? ramadanOffset
        sahurReminderMinutes = try c.decodeIfPresent(Int.self, forKey: .sahurReminderMinutes) ?? sahurReminderMinutes
        sahurPromptShown = try c.decodeIfPresent(Bool.self, forKey: .sahurPromptShown) ?? sahurPromptShown
        kerahatNotificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .kerahatNotificationsEnabled) ?? kerahatNotificationsEnabled
    }
}

/// App, widget ve Live Activity arasında App Group üzerinden paylaşılan ayar deposu.
public struct SettingsStore: @unchecked Sendable {
    public static let appGroup = "group.com.huzur.app"
    private static let key = "huzur.settings.v1"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = UserDefaults(suiteName: SettingsStore.appGroup)) {
        self.defaults = defaults ?? .standard
    }

    public func load(calc: CalcBundle? = nil) -> UserSettings {
        guard let data = defaults.data(forKey: Self.key),
              var settings = try? JSONDecoder().decode(UserSettings.self, from: data)
        else {
            // İlk açılış: rastgele contentSeed'i hemen kalıcı yap ki app ve widget aynı içeriği görsün.
            var fresh = UserSettings()
            fresh.calc = calc
            save(fresh)
            return fresh
        }
        settings.calc = calc
        return settings
    }

    public func save(_ settings: UserSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
