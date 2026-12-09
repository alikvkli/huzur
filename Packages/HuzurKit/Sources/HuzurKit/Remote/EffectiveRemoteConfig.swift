import Foundation

/// `RemoteValues`'un tipli hâli: uygulamanın, widget'ın ve arka plan görevinin okuduğu etkin değerler
/// (RC-FR-023, 025, 030…036). Saf ve ağsızdır; çözülemeyen uzak paket o `kind` için gömülü varsayılana düşer.
public struct EffectiveRemoteConfig: Sendable, Equatable {
    /// Gömülü `config` de çözülemezse kullanılan son çare bayraklar: var olan özellikler açık, metrik kapalı.
    public static let fallbackFlags = FeatureFlags(ramadanMode: true, liveActivity: true, qibla: true, metrics: false, dhikr: true)

    /// Bayraklar (uzak `config.flags`, eksikler gömülü varsayılandan).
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

    public init(values: RemoteValues, embedded: EmbeddedDefaults = .standard) {
        let embeddedConfig = try? ConfigBundle.decode(embedded.data(for: .config))
        let embeddedFlags = embeddedConfig.map { $0.flags.resolved(over: Self.fallbackFlags) } ?? Self.fallbackFlags

        let config = Self.decode(ConfigBundle.self, values, embedded) ?? embeddedConfig
        self.config = config
        flags = config?.flags.resolved(over: embeddedFlags) ?? embeddedFlags
        content = Self.decode(ContentBundle.self, values, embedded)
        ramadan = Self.decode(RamadanBundle.self, values, embedded)
        copy = Self.decode(CopyBundle.self, values, embedded)
        announcements = Self.decode(AnnouncementsBundle.self, values, embedded)
        cities = Self.decode(CitiesBundle.self, values, embedded)
        calc = Self.decode(CalcBundle.self, values, embedded)
        dhikr = Self.decode(DhikrBundle.self, values, embedded)
    }

    /// Yalnızca gömülü varsayılanlar (önbellek yok ya da uzak kapı kapalı).
    public static var embedded: EffectiveRemoteConfig {
        EffectiveRemoteConfig(values: RemoteValues(values: [:]))
    }

    /// Önbellekten (yoksa gömülüden) senkron ve ağsız yükler. Widget eklentisi bunu kullanır (RC-NFR-003).
    public static func load(cache: RemoteCache?) -> EffectiveRemoteConfig {
        EffectiveRemoteConfig(values: RemoteValues.load(cache: cache))
    }

    // MARK: - Birleşik değerler

    public var kerahatCalculator: KerahatCalculator {
        KerahatCalculator(configuration: calc?.kerahat ?? .default)
    }

    public var cityOverrides: CityOverrides { CityOverrides(bundle: cities) }

    /// Gömülü havuzla birleşik içerik (RC-FR-032).
    public func contentRepository(embedded: ContentRepository) -> ContentRepository {
        embedded.merged(with: content)
    }

    /// Gömülü kayıtlarla birleşik Ramazan dönemleri (RC-FR-033).
    public var ramadanPeriods: [RamadanPeriod] {
        RamadanCalendar.mergedPeriods(remote: ramadan)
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

    private static func decode<B: RemoteBundle>(_ type: B.Type, _ values: RemoteValues, _ embedded: EmbeddedDefaults) -> B? {
        let value = values[B.kind]
        if let decoded = try? B.decode(value.data) { return decoded }
        // Önbellekteki paket bu sürümde çözülemiyorsa gömülü varsayılana düş (RC-FR-011, 023).
        guard value.source != .embedded else { return nil }
        return try? B.decode(embedded.data(for: B.kind))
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
        case .cities: (try? CitiesBundle.decode(data)) != nil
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
