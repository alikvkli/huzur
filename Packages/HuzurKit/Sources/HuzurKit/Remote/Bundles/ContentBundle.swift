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

        private enum CodingKeys: String, CodingKey { case id, kind, text, reference, source, reviewed, reviewedAt }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decodeNonBlankString(forKey: .id)
            // Bilinmeyen tür (ör. ileride "dua") bu öğeyi düşürür.
            kind = try c.decode(DailyItem.Kind.self, forKey: .kind)
            text = try c.decodeNonBlankString(forKey: .text)
            reference = try c.decodeNonBlankString(forKey: .reference)
            source = try c.decodeNonBlankString(forKey: .source)
            reviewed = try c.decode(Bool.self, forKey: .reviewed)
            // Uygulama kullanmaz; varsa biçimi doğrulanır (RC-FR-073).
            reviewedAt = c.contains(.reviewedAt) ? try c.decodeUTCTimestamp(forKey: .reviewedAt) : nil
        }

        public var dailyItem: DailyItem {
            DailyItem(id: id, kind: kind, text: text, reference: reference, reviewed: reviewed)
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
