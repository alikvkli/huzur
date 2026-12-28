import Foundation

/// Uzak yayın paketi türleri (sözleşme §3). Bilinmeyen türler çözme sırasında yok sayılır (RC-FR-037).
public enum BundleKind: String, Codable, CaseIterable, Sendable, Hashable {
    case config
    case content
    case ramadan
    case copy
    case announcements
    case cities
    case dhikr
    case calc
    /// Tebrikler (sözleşme §9). İsteğe bağlı: ilk açılışın hazır olma koşuluna girmez.
    case greetings
    /// Dini günler (sözleşme §10). İlk açılışta indirilmesi gerekmez.
    case days
    /// Kur'an metninin adresi (sözleşme §13). İsteğe bağlı.
    case quran
}

/// Manifest içindeki tek bir paket girişi (sözleşme §3.1).
public struct BundleEntry: Codable, Sendable, Equatable, Hashable {
    public let version: Int
    public let sha256: String
    public let minAppVersion: String

    public init(version: Int, sha256: String, minAppVersion: String) {
        self.version = version
        self.sha256 = sha256
        self.minAppVersion = minAppVersion
    }

    /// `minAppVersion` alanının çözülmüş `AppVersion` karşılığı.
    public var parsedMinAppVersion: AppVersion? {
        AppVersion(minAppVersion)
    }

    /// `sha256` alanının sözleşme §7.1 (64 karakter, küçük harf hex) biçimine uygun olup olmadığı.
    public var hasValidSHA256: Bool {
        SHA256Hex.isValidLowercaseHex(sha256)
    }

    /// Paketin verilen uygulama sürümüyle kullanılabilir olup olmadığını döner (RC-FR-009, RC-AC-4).
    public func isCompatible(with appVersion: AppVersion) -> Bool {
        guard let minimum = parsedMinAppVersion else { return false }
        return appVersion >= minimum
    }
}

/// Sözleşme §7.1 / RC-FR-073 uyumlu UTC RFC 3339 (`Z` ile biten) zaman damgası çözümleyici.
public enum RFC3339Timestamp {
    /// `YYYY-MM-DDTHH:MM:SS[.f+]Z` biçimindeki UTC zaman damgasını çözer; `Z` ile bitmiyorsa veya geçersizse `nil` döner.
    public static func parseUTC(_ string: String) -> Date? {
        let bytes = Array(string.utf8)
        // En kısa geçerli değer: "2026-12-08T10:00:00Z" (20 bayt)
        guard bytes.count >= 20,
              bytes.last == 0x5A, // 'Z'
              bytes[4] == 0x2D,   // '-'
              bytes[7] == 0x2D,   // '-'
              bytes[10] == 0x54,  // 'T'
              bytes[13] == 0x3A,  // ':'
              bytes[16] == 0x3A   // ':'
        else {
            return nil
        }

        guard let year = parseDigits(bytes, start: 0, length: 4),
              let month = parseDigits(bytes, start: 5, length: 2),
              let day = parseDigits(bytes, start: 8, length: 2),
              let hour = parseDigits(bytes, start: 11, length: 2),
              let minute = parseDigits(bytes, start: 14, length: 2),
              let second = parseDigits(bytes, start: 17, length: 2)
        else {
            return nil
        }

        guard year >= 1,
              (1...12).contains(month),
              (1...daysInMonth(year: year, month: month)).contains(day),
              (0...23).contains(hour),
              (0...59).contains(minute),
              (0...59).contains(second)
        else {
            return nil
        }

        var nanoseconds = 0
        if bytes.count > 20 {
            guard bytes[19] == 0x2E else { return nil } // '.'
            let fracLength = (bytes.count - 1) - 20
            guard (1...9).contains(fracLength) else { return nil }
            guard var frac = parseDigits(bytes, start: 20, length: fracLength) else { return nil }
            for _ in 0..<(9 - fracLength) {
                frac *= 10
            }
            nanoseconds = frac
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second
        components.nanosecond = nanoseconds
        return calendar.date(from: components)
    }

    public static func isValidUTC(_ string: String) -> Bool {
        parseUTC(string) != nil
    }

    private static func parseDigits(_ bytes: [UInt8], start: Int, length: Int) -> Int? {
        var value = 0
        for offset in 0..<length {
            let b = bytes[start + offset]
            guard (0x30...0x39).contains(b) else { return nil }
            value = value * 10 + Int(b - 0x30)
        }
        return value
    }

    private static func daysInMonth(year: Int, month: Int) -> Int {
        switch month {
        case 1, 3, 5, 7, 8, 10, 12:
            return 31
        case 4, 6, 9, 11:
            return 30
        case 2:
            let isLeap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0)
            return isLeap ? 29 : 28
        default:
            return 0
        }
    }
}

/// İmzalı uzak yayın dizini (sözleşme §3.1).
public struct Manifest: Codable, Sendable, Equatable {
    public static let supportedSchemaVersion = 1

    public let schema: Int
    public let publishedAt: String
    public let bundles: [BundleKind: BundleEntry]
    public let keyId: String
    public let signature: String

    public init(
        schema: Int = Manifest.supportedSchemaVersion,
        publishedAt: String,
        bundles: [BundleKind: BundleEntry],
        keyId: String,
        signature: String
    ) {
        self.schema = schema
        self.publishedAt = publishedAt
        self.bundles = bundles
        self.keyId = keyId
        self.signature = signature
    }

    /// `publishedAt` alanının UTC `Date` karşılığı.
    public var publishedDate: Date? {
        RFC3339Timestamp.parseUTC(publishedAt)
    }

    private enum CodingKeys: String, CodingKey {
        case schema
        case publishedAt
        case bundles
        case keyId
        case signature
    }

    private struct DynamicCodingKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }

        init(stringValue: String) {
            self.stringValue = stringValue
        }

        init?(intValue: Int) {
            return nil
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let schema = try container.decode(Int.self, forKey: .schema)
        let publishedAt = try container.decode(String.self, forKey: .publishedAt)
        guard RFC3339Timestamp.isValidUTC(publishedAt) else {
            throw DecodingError.dataCorruptedError(
                forKey: .publishedAt,
                in: container,
                debugDescription: "publishedAt RFC 3339 UTC ('Z' ile biten) biçiminde olmalıdır: '\(publishedAt)'"
            )
        }
        let keyId = try container.decode(String.self, forKey: .keyId)
        let signature = try container.decode(String.self, forKey: .signature)

        let bundlesContainer = try container.nestedContainer(keyedBy: DynamicCodingKey.self, forKey: .bundles)
        var parsedBundles: [BundleKind: BundleEntry] = [:]
        for key in bundlesContainer.allKeys {
            // RC-FR-037: Tanınmayan kind yok sayılır.
            guard let kind = BundleKind(rawValue: key.stringValue) else { continue }
            parsedBundles[kind] = try bundlesContainer.decode(BundleEntry.self, forKey: key)
        }

        self.schema = schema
        self.publishedAt = publishedAt
        self.bundles = parsedBundles
        self.keyId = keyId
        self.signature = signature
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schema, forKey: .schema)
        try container.encode(publishedAt, forKey: .publishedAt)
        try container.encode(keyId, forKey: .keyId)
        try container.encode(signature, forKey: .signature)

        var bundlesContainer = container.nestedContainer(keyedBy: DynamicCodingKey.self, forKey: .bundles)
        for kind in bundles.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            if let entry = bundles[kind] {
                try bundlesContainer.encode(entry, forKey: DynamicCodingKey(stringValue: kind.rawValue))
            }
        }
    }
}
