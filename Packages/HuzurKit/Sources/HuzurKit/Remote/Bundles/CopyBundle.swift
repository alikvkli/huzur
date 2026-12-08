import Foundation

/// `copy` paketi (sözleşme §3.2). Yalnızca `reviewed: true` ve metni dolu anahtarlar tutulur. (RC-FR-034)
public struct CopyBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.copy

    struct Entry: Decodable {
        let tr: String
        let reviewed: Bool

        private enum CodingKeys: String, CodingKey { case tr, reviewed }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            tr = try c.decodeNonBlankString(forKey: .tr)
            reviewed = try c.decode(Bool.self, forKey: .reviewed)
        }
    }

    /// Onaylı anahtar → Türkçe metin. Uygulamada tanımlı olmayan anahtarlar kapılar tarafından yok sayılır.
    public let reviewedStrings: [String: String]

    private enum CodingKeys: String, CodingKey { case strings }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let entries = try c.decode([String: LossyElement<Entry>].self, forKey: .strings)
        var strings: [String: String] = [:]
        for (key, element) in entries {
            if let entry = element.value, entry.reviewed { strings[key] = entry.tr }
        }
        reviewedStrings = strings
    }
}
