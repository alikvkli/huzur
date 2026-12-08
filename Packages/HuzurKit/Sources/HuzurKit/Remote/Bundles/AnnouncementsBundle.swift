import Foundation

/// Ana ekranda tek satır gösterilen duyuru. Metin düz metindir. (RC-FR-035)
public struct Announcement: Sendable, Hashable, Identifiable, Decodable {
    public let id: String
    public let text: String
    public let startsAt: Date
    public let endsAt: Date
    public let minAppVersion: AppVersion
    public let reviewed: Bool

    private enum CodingKeys: String, CodingKey { case id, text, startsAt, endsAt, minAppVersion, reviewed }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeNonBlankString(forKey: .id)
        text = try c.decodeNonBlankString(forKey: .text)
        startsAt = try c.decodeUTCTimestamp(forKey: .startsAt)
        endsAt = try c.decodeUTCTimestamp(forKey: .endsAt)
        guard startsAt < endsAt else { throw RemoteBundleValidationError("startsAt < endsAt değil") }
        minAppVersion = try c.decode(AppVersion.self, forKey: .minAppVersion)
        reviewed = try c.decode(Bool.self, forKey: .reviewed)
    }

    /// `startsAt ≤ date < endsAt`.
    public func isActive(at date: Date) -> Bool { startsAt <= date && date < endsAt }
}

/// `announcements` paketi (sözleşme §3.2). Yalnızca onaylı ve biçimi geçerli öğeler, paket sırasıyla tutulur.
public struct AnnouncementsBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.announcements

    public let items: [Announcement]

    private enum CodingKeys: String, CodingKey { case items }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decode([LossyElement<Announcement>].self, forKey: .items)
            .compactMap(\.value)
            .filter(\.reviewed)
    }
}

/// Gösterilecek duyuruyu seçer. (RC-FR-035)
public struct AnnouncementPicker: Sendable {
    public let items: [Announcement]

    public init(bundle: AnnouncementsBundle?) {
        items = bundle?.items ?? []
    }

    /// Zaman aralığı, sürüm ve onay koşulunu sağlayan, kullanıcının kapatmadığı ilk duyuru.
    public func current(at date: Date, appVersion: AppVersion, dismissed: Set<String>) -> Announcement? {
        items.first {
            $0.reviewed && $0.isActive(at: date) && appVersion >= $0.minAppVersion && !dismissed.contains($0.id)
        }
    }
}
