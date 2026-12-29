import Foundation

/// `RemoteValues`'un tipli hâli: uygulamanın, widget'ın ve arka plan görevinin okuduğu etkin değerler
/// (RC-FR-023, 025, 030…036). Saf ve ağsızdır.
public struct EffectiveRemoteConfig: Sendable, Equatable {
    /// Eksik bayraklara uygulanan davranış. Metrik için açık onay gerekir.
    public static let fallbackFlags = FeatureFlags(ramadanMode: true, liveActivity: true, qibla: true, metrics: false, dhikr: true, greetings: false)

    /// Etkin özellik bayrakları.
    public let flags: FeatureFlags
    /// Etkin `config` paketi (güncelleme notu için).
    public let config: ConfigBundle?
    public let content: ContentBundle?
    public let ramadan: RamadanBundle?
    public let copy: CopyBundle?
    public let announcements: AnnouncementsBundle?
    public let cities: CitiesBundle?
    public let calc: CalcBundle?
    public let dhikr: DhikrBundle?
    /// İsteğe bağlı paket (sözleşme §9.2); `isReady` buna bakmaz.
    public let greetings: GreetingsBundle?
    public let days: DaysBundle?
    public let quran: QuranBundle?

    public init(values: RemoteValues) {
        let config = Self.decode(ConfigBundle.self, values)
        self.config = config
        flags = config?.flags.resolved(over: Self.fallbackFlags) ?? Self.fallbackFlags
        content = Self.decode(ContentBundle.self, values)
        ramadan = Self.decode(RamadanBundle.self, values)
        copy = Self.decode(CopyBundle.self, values)
        announcements = Self.decode(AnnouncementsBundle.self, values)
        cities = Self.decode(CitiesBundle.self, values)
        calc = Self.decode(CalcBundle.self, values)
        dhikr = Self.decode(DhikrBundle.self, values)
        greetings = Self.decode(GreetingsBundle.self, values)
        days = Self.decode(DaysBundle.self, values)
        quran = Self.decode(QuranBundle.self, values)
    }

    public static var empty: EffectiveRemoteConfig {
        EffectiveRemoteConfig(values: RemoteValues(values: [:]))
    }

    public var isReady: Bool {
        config != nil && content != nil && ramadan != nil && copy != nil
            && announcements != nil && cities?.items.isEmpty == false && calc != nil && dhikr != nil
    }

    public static func load(
        cache: RemoteCache?,
        appVersion: AppVersion = .current,
        verifier: SignatureVerifier = TrustedKeys.production
    ) -> EffectiveRemoteConfig {
        EffectiveRemoteConfig(values: RemoteValues.load(cache: cache, appVersion: appVersion, verifier: verifier))
    }

    // MARK: - Birleşik değerler

    public var kerahatCalculator: KerahatCalculator {
        KerahatCalculator(configuration: calc?.kerahat ?? .default)
    }

    public var cityOverrides: CityOverrides { CityOverrides(bundle: cities) }

    public var contentRepository: ContentRepository {
        ContentRepository(bundle: content)
    }

    public var ramadanPeriods: [RamadanPeriod] {
        ramadan?.years.map(\.period) ?? []
    }

    public func religiousDaysCalendar(at now: Date) -> ReligiousDaysCalendar? {
        guard flags.religiousDays else { return nil }
        return ReligiousDaysCalendar(days: days, ramadan: ramadan, now: now, hijriOffset: calc?.defaults.hijriOffset ?? 0)
    }

    public var religiousDaysCopy: ReligiousDaysCopy {
        ReligiousDaysCopy(bundle: copy)
    }

    public var remoteCopy: RemoteCopy { RemoteCopy(bundle: copy) }
    public var ramadanCopy: RamadanCopy {
        RamadanCopy(bundle: copy)
    }

    /// Uygulama sürümü desteklenen en düşük sürümden eskiyse güncelleme notu (RC-FR-031).
    public func updateNotice(for appVersion: AppVersion) -> UpdateNotice? {
        config?.updateNotice(for: appVersion)
    }

    /// Gösterilecek duyuru (RC-FR-035).
    public func announcement(at date: Date, appVersion: AppVersion, dismissed: Set<String>) -> Announcement? {
        guard flags.announcements else { return nil }
        return AnnouncementPicker(bundle: announcements).current(at: date, appVersion: appVersion, dismissed: dismissed)
    }

    private static func decode<B: RemoteBundle>(_ type: B.Type, _ values: RemoteValues) -> B? {
        guard let data = values[B.kind]?.data else { return nil }
        return try? B.decode(data)
    }
}

extension RemoteBundleValidation {
    /// Paketi `kind`'ına karşılık gelen tipli modelle çözer; çözülemeyen paket reddedilir (RC-FR-011).
    public static let typed: RemoteConfigClient.BundleValidator = { kind, data in
        switch kind {
        case .config: (try? ConfigBundle.decode(data)) != nil
        case .content: (try? ContentBundle.decode(data)) != nil
        case .ramadan: (try? RamadanBundle.decode(data)) != nil
        case .copy: (try? CopyBundle.decode(data)) != nil
        case .announcements: (try? AnnouncementsBundle.decode(data)) != nil
        case .calc: (try? CalcBundle.decode(data)) != nil
        case .dhikr: (try? DhikrBundle.decode(data)) != nil
        case .days: (try? DaysBundle.decode(data)) != nil
        case .quran: (try? QuranBundle.decode(data)) != nil
        case .greetings: (try? GreetingsBundle.decode(data)) != nil
        case .cities: (try? CitiesBundle.decode(data).items.isEmpty) == false
        }
    }
}

extension SavedLocation {
    /// Listeden seçilmiş şehrin (plaka kodu olan) koordinatına uzak düzeltmeyi uygular (RC-FR-036).
    ///
    /// - Parameter base: Şehrin uygulamaya gömülü merkez koordinatı. Düzeltme kalkarsa buna dönülür.
    /// - Returns: Koordinat değiştiyse güncellenmiş konum; cihaz konumu (plaka yok) ya da değişiklik yoksa `nil`.
    public func applyingCityOverrides(_ overrides: CityOverrides, base: Coordinates) -> SavedLocation? {
        guard let plateCode else { return nil }
        let corrected = overrides.apply(to: base, plateCode: plateCode)
        guard corrected != coordinates else { return nil }
        var copy = self
        copy.coordinates = corrected
        return copy
    }
}
