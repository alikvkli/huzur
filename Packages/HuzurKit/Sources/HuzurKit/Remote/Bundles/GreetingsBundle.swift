import Foundation

/// Tebrik dosyası: sha256 adresli (sözleşme §9.1).
public struct GreetingFile: Sendable, Hashable {
    public enum Format: String, Sendable, Hashable {
        case jpg, mp4
    }

    public let sha256: String
    public let bytes: Int
    public let format: Format

    public init(sha256: String, bytes: Int, format: Format) {
        self.sha256 = sha256
        self.bytes = bytes
        self.format = format
    }

    /// `{PUBLIC_BASE_URL}` altındaki yol.
    public var path: String { "v1/greetings/\(sha256).\(format.rawValue)" }
}

/// Tek bir tebrik: görsel ya da video (sözleşme §9.1).
public struct Greeting: Sendable, Hashable, Identifiable {
    public enum Media: Sendable, Hashable {
        case image(thumb: GreetingFile, full: GreetingFile)
        case video(poster: GreetingFile, video: GreetingFile, durationMs: Int)
    }

    public let id: String
    public let category: String
    /// `full` ya da `video` dosyasının piksel boyutu.
    public let width: Int
    public let height: Int
    /// `#RRGGBB` baskın renk.
    public let color: String
    /// VoiceOver metni.
    public let alt: String
    /// Ait olduğu özel gün; görünürlüğü etkilemez.
    public let date: CivilDate?
    public let visibleFrom: CivilDate?
    public let visibleUntil: CivilDate?
    public let sortOrder: Int
    public let media: Media

    public var isVideo: Bool {
        if case .video = media { return true }
        return false
    }

    /// Hemen gösterilen küçük dosya: küçük görsel ya da poster.
    public var previewFile: GreetingFile {
        switch media {
        case .image(let thumb, _): thumb
        case .video(let poster, _, _): poster
        }
    }

    /// Paylaşılan ve kaydedilen dosya: tam boy görsel ya da video.
    public var primaryFile: GreetingFile {
        switch media {
        case .image(_, let full): full
        case .video(_, let video, _): video
        }
    }

    /// İki uç dahil görünürlük aralığı.
    public func isVisible(on day: CivilDate) -> Bool {
        if let visibleFrom, day < visibleFrom { return false }
        if let visibleUntil, day > visibleUntil { return false }
        return true
    }
}

/// `greetings` paketi (sözleşme §9.1). Geçersiz ya da tanınmayan türdeki öğe atlanır.
public struct GreetingsBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.greetings

    public struct Category: Sendable, Hashable, Identifiable, Decodable {
        public let key: String
        public let name: String
        public let sortOrder: Int
        public var id: String { key }

        private enum CodingKeys: String, CodingKey { case key, name, sortOrder }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            key = try c.decodeNonBlankString(forKey: .key)
            name = try c.decodeNonBlankString(forKey: .name)
            sortOrder = try c.decode(Int.self, forKey: .sortOrder)
        }
    }

    /// `sortOrder` sırasıyla.
    public let categories: [Category]
    public let items: [Greeting]
    /// Paketteki bütün kimlikler (atlanan öğeler dahil); favori temizliği buna bakar, böylece bu sürümün
    /// tanımadığı bir öğenin favorisi silinmez.
    public let packageIDs: Set<String>

    private enum CodingKeys: String, CodingKey { case categories, items }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        var keys: Set<String> = []
        categories = try c.decode([LossyElement<Category>].self, forKey: .categories)
            .compactMap(\.value)
            .filter { keys.insert($0.key).inserted }
            .sorted { ($0.sortOrder, $0.key) < ($1.sortOrder, $1.key) }
        var ids: Set<String> = []
        items = try c.decode([LossyElement<Item>].self, forKey: .items)
            .compactMap(\.value?.greeting)
            .filter { keys.contains($0.category) && ids.insert($0.id).inserted }
        packageIDs = Set(try c.decode([LossyElement<ItemID>].self, forKey: .items).compactMap(\.value?.id))
    }

    private struct ItemID: Decodable {
        let id: String
    }

    private struct Item: Decodable {
        let greeting: Greeting

        private enum CodingKeys: String, CodingKey {
            case id, type, category, width, height, color, alt, date, visibleFrom, visibleUntil, sortOrder
            case thumb, full, poster, video, durationMs, reviewed
        }

        private struct File: Decodable {
            let sha256: String
            let bytes: Int
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            func file(_ key: CodingKeys, _ format: GreetingFile.Format) throws -> GreetingFile {
                let raw = try c.decode(File.self, forKey: key)
                guard SHA256Hex.isValidLowercaseHex(raw.sha256), raw.bytes > 0 else {
                    throw RemoteBundleValidationError("Geçersiz dosya alanı: \(key.stringValue)")
                }
                return GreetingFile(sha256: raw.sha256, bytes: raw.bytes, format: format)
            }
            func day(_ key: CodingKeys) throws -> CivilDate? {
                guard c.contains(key), try !c.decodeNil(forKey: key) else { return nil }
                return try c.decodeCalendarDay(forKey: key)
            }

            let media: Greeting.Media
            switch try c.decode(String.self, forKey: .type) {
            case "image":
                media = .image(thumb: try file(.thumb, .jpg), full: try file(.full, .jpg))
            case "video":
                let duration = try c.decode(Int.self, forKey: .durationMs)
                guard (1...60_000).contains(duration) else { throw RemoteBundleValidationError("durationMs aralık dışında") }
                media = .video(poster: try file(.poster, .jpg), video: try file(.video, .mp4), durationMs: duration)
            case let type:
                throw RemoteBundleValidationError("Bilinmeyen tür: \(type)")
            }

            let width = try c.decode(Int.self, forKey: .width)
            let height = try c.decode(Int.self, forKey: .height)
            let color = try c.decode(String.self, forKey: .color)
            let sortOrder = try c.decode(Int.self, forKey: .sortOrder)
            let visibleFrom = try day(.visibleFrom)
            let visibleUntil = try day(.visibleUntil)
            guard width > 0, height > 0, sortOrder >= 0,
                  color.utf8.count == 7, color.first == "#", color.dropFirst().allSatisfy(\.isHexDigit),
                  (try? c.decodeIfPresent(Bool.self, forKey: .reviewed)) != false
            else { throw RemoteBundleValidationError("Geçersiz tebrik alanı") }
            if let visibleFrom, let visibleUntil, visibleFrom > visibleUntil {
                throw RemoteBundleValidationError("visibleFrom > visibleUntil")
            }

            greeting = Greeting(
                id: try c.decodeNonBlankString(forKey: .id),
                category: try c.decodeNonBlankString(forKey: .category),
                width: width,
                height: height,
                color: color,
                alt: try c.decodeNonBlankString(forKey: .alt),
                date: try day(.date),
                visibleFrom: visibleFrom,
                visibleUntil: visibleUntil,
                sortOrder: sortOrder,
                media: media
            )
        }
    }
}
