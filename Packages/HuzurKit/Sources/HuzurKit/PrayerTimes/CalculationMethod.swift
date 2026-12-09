import Foundation

/// İkindi vakti gölge katsayısı. (FR-003)
public enum AsrMethod: String, Codable, CaseIterable, Sendable {
    /// Asr-ı evvel (Şafii, Maliki, Hanbeli — Diyanet de bunu kullanır). Gölge = 1× boy.
    case standard
    /// Asr-ı sani (Hanefi). Gölge = 2× boy.
    case hanafi

    public var shadowFactor: Double { self == .standard ? 1 : 2 }

    public var displayName: String {
        switch self {
        case .standard: String(localized: "Asr-ı evvel (Diyanet)")
        case .hanafi: String(localized: "Asr-ı sânî")
        }
    }

    public var caption: String {
        switch self {
        case .standard:
            String(localized: "İkindi, gölge boyun bir katı olunca girer. Diyanet bu hesabı kullanır.")
        case .hanafi:
            String(localized: "İkindi, gölge boyun iki katı olunca girer. Diyanet takviminden daha geç çıkar.")
        }
    }
}

/// Güneş konumunun (deklinasyon δ, zaman denklemi EqT) hangi anda hesaplandığı.
public enum SolarEphemeris: String, Codable, Sendable, Hashable {
    /// Her vakit için δ/EqT o vaktin kendi anında hesaplanır (astronomik olarak en doğru).
    case perPrayer
    /// δ/EqT günde bir kez, tarihin 0h UT anında hesaplanır ve tüm vakitlerde kullanılır.
    /// Diyanet takvimi bu yaklaşımla örtüşür: 81 il × 365 gün regresyonunda birebir eşleşme
    /// %67,5'ten %93,7'ye çıkar, en büyük sapma 2 dk'dan 1 dk'ya iner (T-040, NFR-002).
    case dailyAtMidnightUT
}

/// Hesaplama parametreleri. Açılar derece, temkinler dakikadır.
public struct CalculationParameters: Codable, Sendable, Hashable {
    public var fajrAngle: Double
    /// `ishaInterval` doluysa yatsı = akşam + interval (dk); aksi halde açıyla hesaplanır.
    public var ishaAngle: Double
    public var ishaInterval: Int?
    /// Diyanet "temkin" dakikaları / yöntem sabit düzeltmeleri.
    public var temkin: [Prayer: Int]
    public var solarEphemeris: SolarEphemeris

    public init(
        fajrAngle: Double,
        ishaAngle: Double,
        ishaInterval: Int? = nil,
        temkin: [Prayer: Int] = [:],
        solarEphemeris: SolarEphemeris = .perPrayer
    ) {
        self.fajrAngle = fajrAngle
        self.ishaAngle = ishaAngle
        self.ishaInterval = ishaInterval
        self.temkin = temkin
        self.solarEphemeris = solarEphemeris
    }

    /// Temkinsiz, astronomik değerler (test ve karşılaştırma için).
    public func withoutTemkin() -> CalculationParameters {
        var copy = self
        copy.temkin = [:]
        return copy
    }
}

/// Desteklenen hesaplama yöntemleri. Varsayılan: Diyanet. (FR-002, FR-003)
public enum CalculationMethod: String, Codable, CaseIterable, Sendable, Identifiable {
    case diyanet, muslimWorldLeague, isna, ummAlQura, egypt

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .diyanet: String(localized: "Diyanet İşleri Başkanlığı (Türkiye)")
        case .muslimWorldLeague: String(localized: "Muslim World League")
        case .isna: String(localized: "ISNA (Kuzey Amerika)")
        case .ummAlQura: String(localized: "Ümmü'l-Kurâ (Mekke)")
        case .egypt: String(localized: "Mısır Genel Araştırma Kurumu")
        }
    }

    public var parameters: CalculationParameters {
        switch self {
        case .diyanet:
            // İmsak 18°, Yatsı 17°; temkin: Güneş −7, Öğle +5, İkindi +4, Akşam +7.
            // Güneş konumu günde bir kez (0h UT) — Diyanet resmi takvimiyle doğrulandı (T-040).
            CalculationParameters(
                fajrAngle: 18, ishaAngle: 17,
                temkin: [.gunes: -7, .ogle: 5, .ikindi: 4, .aksam: 7],
                solarEphemeris: .dailyAtMidnightUT
            )
        case .muslimWorldLeague:
            CalculationParameters(fajrAngle: 18, ishaAngle: 17, temkin: [.ogle: 1])
        case .isna:
            CalculationParameters(fajrAngle: 15, ishaAngle: 15, temkin: [.ogle: 1])
        case .ummAlQura:
            CalculationParameters(fajrAngle: 18.5, ishaAngle: 0, ishaInterval: 90)
        case .egypt:
            CalculationParameters(fajrAngle: 19.5, ishaAngle: 17.5, temkin: [.ogle: 1])
        }
    }
}
