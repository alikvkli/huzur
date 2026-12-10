import Foundation

/// Bir artışın sonucu. `.targetReached` güçlü haptik için kullanılır. (ZK-FR-011, 024)
public enum DhikrEvent: Sendable, Hashable {
    case counted
    case targetReached
}

/// Zikir doğrulama hataları. (ZK-FR-021)
public enum DhikrValidationError: Error, Sendable, Hashable {
    case emptyName
    case nameTooLong
    case targetOutOfRange
}

/// Kullanıcının saydığı tek bir zikir.
public struct Dhikr: Codable, Sendable, Hashable, Identifiable {
    public static let maxNameLength = 40
    public static let targetRange = 1...9999

    public var id: UUID
    public var name: String
    public var target: Int?
    public var count: Int
    public var rounds: Int
    /// Gömülü katalogdan geldiyse anahtarı; kullanıcı zikrinde `nil`.
    public var builtInKey: String?

    public init(
        id: UUID = UUID(),
        name: String,
        target: Int? = nil,
        count: Int = 0,
        rounds: Int = 0,
        builtInKey: String? = nil
    ) {
        self.id = id
        self.name = name
        self.target = target
        self.count = max(0, count)
        self.rounds = max(0, rounds)
        self.builtInKey = builtInKey
    }

    /// Doğrulanmış yeni zikir. Ad baştan/sondan kırpılır. (ZK-FR-021)
    public static func validated(name: String, target: Int?, builtInKey: String? = nil) throws -> Dhikr {
        let trimmed = try validateName(name)
        try validateTarget(target)
        return Dhikr(name: trimmed, target: target, builtInKey: builtInKey)
    }

    /// Kırpılmış adı döner; boşsa ya da 40 karakteri aşıyorsa hata.
    @discardableResult
    public static func validateName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw DhikrValidationError.emptyName }
        guard trimmed.count <= maxNameLength else { throw DhikrValidationError.nameTooLong }
        return trimmed
    }

    /// Hedef ya yoktur ya da 1…9999 aralığındadır.
    public static func validateTarget(_ target: Int?) throws {
        if let target, !targetRange.contains(target) { throw DhikrValidationError.targetOutOfRange }
    }

    /// Sayımı 1 artırır. Hedefe ulaşılınca sayım 0'a döner ve tur 1 artar. (ZK-FR-024)
    @discardableResult
    public mutating func increment() -> DhikrEvent {
        count += 1
        if let target, target > 0, count >= target {
            count = 0
            rounds += 1
            return .targetReached
        }
        return .counted
    }

    /// Sayımı 1 azaltır; 0'ın altına inmez. (ZK-FR-002)
    public mutating func decrement() {
        count = max(0, count - 1)
    }

    /// Sayımı ve turu sıfırlar. Onay arayüzde istenir. (ZK-FR-003)
    public mutating func reset() {
        count = 0
        rounds = 0
    }

    private enum CodingKeys: String, CodingKey { case id, name, target, count, rounds, builtInKey }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        target = try c.decodeIfPresent(Int.self, forKey: .target)
        count = max(0, try c.decodeIfPresent(Int.self, forKey: .count) ?? 0)
        rounds = max(0, try c.decodeIfPresent(Int.self, forKey: .rounds) ?? 0)
        builtInKey = try c.decodeIfPresent(String.self, forKey: .builtInKey)
    }
}
