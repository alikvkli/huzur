import Foundation

/// Uzak yayın paketi modeli (sözleşme §3.2). (RC-FR-011, 013)
///
/// Ortak kurallar:
/// - Bilinmeyen alanlar yok sayılır (ileri uyumluluk).
/// - Paket düzeyinde zorunlu alan eksikse, tip uyuşmuyorsa ya da JSON bozuksa `decode` hata fırlatır;
///   çağıran o `kind` için önceki önbelleğe ya da gömülü varsayılana döner.
/// - Tek bir öğe geçersizse yalnızca o öğe atlanır; paketin geri kalanı kullanılır.
/// - `reviewed` taşıyan öğelerde yalnızca `reviewed: true` olanlar tutulur (Anayasa III, savunma derinliği).
public protocol RemoteBundle: Decodable, Sendable {
    static var kind: BundleKind { get }
}

extension RemoteBundle {
    /// Doğrulanmış (SHA-256'sı eşleşmiş) paket baytlarını çözer ve alan doğrulamasını uygular.
    public static func decode(_ data: Data) throws -> Self {
        try JSONDecoder().decode(Self.self, from: data)
    }
}

/// Dizi/sözlük öğesini hata fırlatmadan çözer; geçersiz öğe `nil` olur ve atlanır.
struct LossyElement<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: Decoder) throws {
        value = try? Value(from: decoder)
    }
}

/// Öğe doğrulama hatası; yalnızca ilgili öğeyi düşürmek için kullanılır.
struct RemoteBundleValidationError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

extension KeyedDecodingContainer {
    /// Boşluktan arındırıldığında boş olmayan zorunlu metin.
    func decodeNonBlankString(forKey key: Key) throws -> String {
        let value = try decode(String.self, forKey: key)
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "Boş metin")
        }
        return value
    }

    /// `YYYY-MM-DD` biçimli zorunlu takvim günü (RC-FR-073).
    func decodeCalendarDay(forKey key: Key) throws -> CivilDate {
        let raw = try decode(String.self, forKey: key)
        guard let day = CivilDate(strictISO: raw) else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "YYYY-MM-DD değil: \(raw)")
        }
        return day
    }

    /// UTC RFC 3339 (`Z` ile biten) zorunlu zaman damgası (RC-FR-073).
    func decodeUTCTimestamp(forKey key: Key) throws -> Date {
        let raw = try decode(String.self, forKey: key)
        guard let date = RFC3339Timestamp.parseUTC(raw) else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "RFC 3339 UTC değil: \(raw)")
        }
        return date
    }
}
