import Foundation

public struct DhikrBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.dhikr

    public struct Item: Decodable, Sendable, Hashable {
        public let key: String
        public let name: String
        public let target: Int
        public let source: String
        public let sortOrder: Int
        public let reviewed: Bool?

        var entry: DhikrCatalogEntry? {
            guard !key.isEmpty, (0...9999).contains(target), reviewed != false,
                  !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { return nil }
            return DhikrCatalogEntry(key: key, name: name, target: target == 0 ? nil : target,
                                     source: source, reviewed: true)
        }
    }

    public let items: [Item]
    public var catalog: DhikrCatalog { DhikrCatalog(entries: items.compactMap(\.entry)) }

    private enum CodingKeys: String, CodingKey { case items }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decode([LossyElement<Item>].self, forKey: .items)
            .compactMap(\.value)
            .sorted { ($0.sortOrder, $0.key) < ($1.sortOrder, $1.key) }
    }
}
