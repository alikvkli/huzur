import Foundation

/// Uzaktan açılıp kapatılabilen özellikler. Bayrak yalnızca var olan bir özelliği gizler. (RC-FR-030)
public struct FeatureFlags: Sendable, Hashable, Codable {
    public var ramadanMode: Bool
    public var liveActivity: Bool
    public var qibla: Bool
    public var metrics: Bool
    /// Zikirmatik. Kapalıyken giriş noktaları gizlenir, kayıtlı sayımlar silinmez. (ZK-FR-042)
    public var dhikr: Bool
    public var tracking: Bool
    public var kerahat: Bool
    public var dailyContent: Bool
    public var favorites: Bool
    public var widgets: Bool
    public var announcements: Bool
    public var greetings: Bool
    public var greetingSuggestions: Bool
    public var religiousDays: Bool
    public var hatimGroups: Bool
    /// Cüz okuma ekranı (sözleşme §13.3).
    public var quranReader: Bool

    public init(ramadanMode: Bool, liveActivity: Bool, qibla: Bool, metrics: Bool, dhikr: Bool = true, tracking: Bool = true, kerahat: Bool = false, dailyContent: Bool = true, favorites: Bool = true, widgets: Bool = true, announcements: Bool = true, greetings: Bool = false, greetingSuggestions: Bool = false, religiousDays: Bool = false, hatimGroups: Bool = false, quranReader: Bool = false) {
        self.ramadanMode = ramadanMode
        self.liveActivity = liveActivity
        self.qibla = qibla
        self.metrics = metrics
        self.dhikr = dhikr
        self.tracking = tracking
        self.kerahat = kerahat
        self.dailyContent = dailyContent
        self.favorites = favorites
        self.widgets = widgets
        self.announcements = announcements
        self.greetings = greetings
        self.greetingSuggestions = greetingSuggestions
        self.religiousDays = religiousDays
        self.hatimGroups = hatimGroups
        self.quranReader = quranReader
    }

    private enum CodingKeys: String, CodingKey { case ramadanMode, liveActivity, qibla, metrics, dhikr, tracking, kerahat, dailyContent, favorites, widgets, announcements, greetings, greetingSuggestions, religiousDays, hatimGroups, quranReader }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ramadanMode = try c.decode(Bool.self, forKey: .ramadanMode)
        liveActivity = try c.decode(Bool.self, forKey: .liveActivity)
        qibla = try c.decode(Bool.self, forKey: .qibla)
        metrics = try c.decode(Bool.self, forKey: .metrics)
        // Eski kayıtlarda yoktur; bayrak varsayılan olarak açık.
        dhikr = try c.decodeIfPresent(Bool.self, forKey: .dhikr) ?? true
        tracking = try c.decodeIfPresent(Bool.self, forKey: .tracking) ?? true
        kerahat = try c.decodeIfPresent(Bool.self, forKey: .kerahat) ?? false
        dailyContent = try c.decodeIfPresent(Bool.self, forKey: .dailyContent) ?? true
        favorites = try c.decodeIfPresent(Bool.self, forKey: .favorites) ?? true
        widgets = try c.decodeIfPresent(Bool.self, forKey: .widgets) ?? true
        announcements = try c.decodeIfPresent(Bool.self, forKey: .announcements) ?? true
        greetings = try c.decodeIfPresent(Bool.self, forKey: .greetings) ?? false
        greetingSuggestions = try c.decodeIfPresent(Bool.self, forKey: .greetingSuggestions) ?? false
        religiousDays = try c.decodeIfPresent(Bool.self, forKey: .religiousDays) ?? false
        hatimGroups = try c.decodeIfPresent(Bool.self, forKey: .hatimGroups) ?? false
        quranReader = try c.decodeIfPresent(Bool.self, forKey: .quranReader) ?? false
    }
}

/// `config.flags`: pakette bulunan bayraklar. Eksik bayrak `nil`dır ve özelliğin yerel davranışını kullanır; bilinmeyen bayrak yok sayılır.
public struct FlagOverrides: Sendable, Hashable, Decodable {
    public let ramadanMode: Bool?
    public let liveActivity: Bool?
    public let qibla: Bool?
    public let metrics: Bool?
    public let dhikr: Bool?
    public let tracking: Bool?
    public let kerahat: Bool?
    public let dailyContent: Bool?
    public let favorites: Bool?
    public let widgets: Bool?
    public let announcements: Bool?
    public let greetings: Bool?
    public let greetingSuggestions: Bool?
    public let religiousDays: Bool?
    public let hatimGroups: Bool?
    public let quranReader: Bool?

    public init(ramadanMode: Bool? = nil, liveActivity: Bool? = nil, qibla: Bool? = nil, metrics: Bool? = nil, dhikr: Bool? = nil, tracking: Bool? = nil, kerahat: Bool? = nil, dailyContent: Bool? = nil, favorites: Bool? = nil, widgets: Bool? = nil, announcements: Bool? = nil, greetings: Bool? = nil, greetingSuggestions: Bool? = nil, religiousDays: Bool? = nil, hatimGroups: Bool? = nil, quranReader: Bool? = nil) {
        self.ramadanMode = ramadanMode
        self.liveActivity = liveActivity
        self.qibla = qibla
        self.metrics = metrics
        self.dhikr = dhikr
        self.tracking = tracking
        self.kerahat = kerahat
        self.dailyContent = dailyContent
        self.favorites = favorites
        self.widgets = widgets
        self.announcements = announcements
        self.greetings = greetings
        self.greetingSuggestions = greetingSuggestions
        self.religiousDays = religiousDays
        self.hatimGroups = hatimGroups
        self.quranReader = quranReader
    }

    /// Paketteki bayrakları yerel davranışın üzerine uygular.
    public func resolved(over defaults: FeatureFlags) -> FeatureFlags {
        FeatureFlags(
            ramadanMode: ramadanMode ?? defaults.ramadanMode,
            liveActivity: liveActivity ?? defaults.liveActivity,
            qibla: qibla ?? defaults.qibla,
            metrics: metrics ?? defaults.metrics,
            dhikr: dhikr ?? defaults.dhikr,
            tracking: tracking ?? defaults.tracking,
            kerahat: kerahat ?? defaults.kerahat,
            dailyContent: dailyContent ?? defaults.dailyContent,
            favorites: favorites ?? defaults.favorites,
            widgets: widgets ?? defaults.widgets,
            announcements: announcements ?? defaults.announcements,
            greetings: greetings ?? defaults.greetings,
            greetingSuggestions: greetingSuggestions ?? defaults.greetingSuggestions,
            religiousDays: religiousDays ?? defaults.religiousDays,
            hatimGroups: hatimGroups ?? defaults.hatimGroups,
            quranReader: quranReader ?? defaults.quranReader
        )
    }
}

/// `config.updateMessage`. `url` yalnızca `https://apps.apple.com/` ile başlıyorsa tutulur. (RC-FR-031)
public struct UpdateMessage: Sendable, Hashable, Decodable {
    public static let allowedURLPrefix = "https://apps.apple.com/"

    public let title: String
    public let body: String
    public let url: URL?

    private enum CodingKeys: String, CodingKey { case title, body, url }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeNonBlankString(forKey: .title)
        body = try c.decodeNonBlankString(forKey: .body)
        let raw = (try? c.decodeIfPresent(String.self, forKey: .url)) ?? nil
        if let raw, raw.hasPrefix(Self.allowedURLPrefix) {
            url = URL(string: raw)
        } else {
            url = nil
        }
    }
}

/// Ana ekrandaki kapatılabilir güncelleme notu. `title`/`body` `nil` ise yerel nötr metin gösterilir. (RC-FR-031)
public struct UpdateNotice: Sendable, Hashable {
    public let title: String?
    public let body: String?
    public let url: URL?
}

/// `config` paketi (sözleşme §3.2). (RC-FR-030, 031)
public struct ConfigBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.config

    public let flags: FlagOverrides
    public let minSupportedAppVersion: AppVersion
    /// Bozuk ya da eksik alanlı mesaj yok sayılır (`nil`); bayraklar yine uygulanır.
    public let updateMessage: UpdateMessage?
    /// Panelden gelen ezan sesi (§8.5); eksik/`null` → gömülü varsayılan.
    public let audio: AudioConfig?

    private enum CodingKeys: String, CodingKey { case flags, minSupportedAppVersion, updateMessage, audio }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        flags = try c.decode(FlagOverrides.self, forKey: .flags)
        minSupportedAppVersion = try c.decode(AppVersion.self, forKey: .minSupportedAppVersion)
        updateMessage = (try? c.decodeIfPresent(UpdateMessage.self, forKey: .updateMessage)) ?? nil
        audio = (try? c.decodeIfPresent(AudioConfig.self, forKey: .audio)) ?? nil
    }

    /// Uygulama sürümü `minSupportedAppVersion`'dan küçükse gösterilecek not; değilse `nil`.
    /// Uygulama hiçbir koşulda kilitlenmez ya da işlevini kısıtlamaz.
    public func updateNotice(for appVersion: AppVersion) -> UpdateNotice? {
        guard appVersion < minSupportedAppVersion else { return nil }
        return UpdateNotice(title: updateMessage?.title, body: updateMessage?.body, url: updateMessage?.url)
    }
}
