import Foundation

/// `content` paketi (sözleşme §3.2). Yalnızca `reviewed: true`, künyesi (`reference`, `source`) dolu ve
/// biçimi geçerli öğeler tutulur. (RC-FR-013, 032, 073)
public struct ContentBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.content

    public struct Item: Sendable, Hashable, Decodable {
        public let id: String
        public let kind: DailyItem.Kind
        public let text: String
        public let reference: String
        public let source: String
        public let reviewed: Bool
        public let reviewedAt: Date?
        public let date: CivilDate?
        /// Geçersiz detay düşer, öğe kalır (sözleşme §12.2).
        public let detail: DailyDetail?

        private enum CodingKeys: String, CodingKey { case id, kind, text, reference, source, reviewed, reviewedAt, date, detail }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decodeNonBlankString(forKey: .id)
            kind = try c.decode(DailyItem.Kind.self, forKey: .kind)
            text = try c.decodeNonBlankString(forKey: .text)
            reference = try c.decodeNonBlankString(forKey: .reference)
            source = try c.decodeNonBlankString(forKey: .source)
            reviewed = try c.decode(Bool.self, forKey: .reviewed)
            // Uygulama kullanmaz; varsa biçimi doğrulanır (RC-FR-073).
            reviewedAt = try c.decodeIfPresent(String.self, forKey: .reviewedAt).map { _ in try c.decodeUTCTimestamp(forKey: .reviewedAt) }
            date = try c.decodeIfPresent(String.self, forKey: .date).map { _ in try c.decodeCalendarDay(forKey: .date) }
            detail = try? c.decodeIfPresent(DailyDetail.self, forKey: .detail)
        }

        public var dailyItem: DailyItem {
            DailyItem(id: id, kind: kind, text: text, reference: reference, reviewed: reviewed, date: date, detail: detail)
        }
    }

    public let items: [Item]

    private enum CodingKeys: String, CodingKey { case items }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decode([LossyElement<Item>].self, forKey: .items)
            .compactMap(\.value)
            .filter(\.reviewed)
    }
}
