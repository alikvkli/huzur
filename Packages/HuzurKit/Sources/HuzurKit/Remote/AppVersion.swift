import Foundation

/// Uygulama sürümü semver gösterimi ve karşılaştırması (eksik bileşen 0 kabul edilir: `1.0 == 1.0.0`).
/// (RC-FR-009, RC-AC-4)
public struct AppVersion: Sendable, Equatable, Hashable, Comparable, LosslessStringConvertible, Codable {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public static var current: AppVersion {
        let raw = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        return AppVersion(raw) ?? AppVersion(major: 1)
    }

    public init(major: Int, minor: Int = 0, patch: Int = 0) {
        precondition(major >= 0 && minor >= 0 && patch >= 0, "Sürüm bileşenleri negatif olamaz.")
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    /// `"1"`, `"1.0"` veya `"1.0.0"` biçimindeki sürüm dizgisini çözer; geçersizse `nil` döner.
    public init?(_ description: String) {
        guard !description.isEmpty else { return nil }
        let parts = description.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }

        guard let major = Self.parseComponent(parts[0]) else { return nil }
        let minor: Int
        if parts.count >= 2 {
            guard let parsed = Self.parseComponent(parts[1]) else { return nil }
            minor = parsed
        } else {
            minor = 0
        }
        let patch: Int
        if parts.count == 3 {
            guard let parsed = Self.parseComponent(parts[2]) else { return nil }
            patch = parsed
        } else {
            patch = 0
        }

        self.major = major
        self.minor = minor
        self.patch = patch
    }

    public var description: String {
        "\(major).\(minor).\(patch)"
    }

    public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let parsed = AppVersion(raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Geçersiz AppVersion dizgisi: '\(raw)'"
            )
        }
        self = parsed
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }

    private static func parseComponent(_ substring: Substring) -> Int? {
        let utf8 = substring.utf8
        guard !utf8.isEmpty else { return nil }
        if utf8.count > 1, utf8.first == 0x30 {
            return nil
        }
        for byte in utf8 where !(0x30...0x39).contains(byte) {
            return nil
        }
        return Int(substring)
    }
}
