import Foundation

/// Kıble hesabının sonucu. (K-FR-001, K-FR-003)
public enum QiblaResult: Sendable, Equatable {
    /// Gerçek kuzeye göre saat yönünde, [0, 360) aralığında kıble açısı (derece).
    case bearing(Double)
    /// Kâbe'ye 1 km'den yakın; açı anlamsızdır.
    case nearKaaba
}

/// Kıble yönü hesabı. Saf fonksiyonlardır; UI ve CoreLocation'dan bağımsızdır. (K-FR-002)
public enum Qibla {
    /// Kâbe'nin koordinatı (21.4225° K, 39.8262° D).
    public static let kaaba = Coordinates(latitude: 21.4225, longitude: 39.8262)

    /// Bu mesafenin altında pusula yerine "Kâbe'nin yakınındasınız" gösterilir. (K-FR-003)
    public static let nearKaabaThresholdMeters: Double = 1_000

    private static let earthRadiusMeters: Double = 6_371_008.8

    /// Kullanıcının koordinatından Kâbe'ye giden büyük daire rotasının başlangıç kerterizi. (K-FR-001)
    /// `θ = atan2(sin Δλ, cos φ₁·tan φ₂ − sin φ₁·cos Δλ)`; `tan φ₂` yerine eşdeğer ve kutupta
    /// tanımlı biçim `cos φ₁·sin φ₂ − sin φ₁·cos φ₂·cos Δλ` (pay ve paydanın `cos φ₂` ile çarpımı) kullanılır.
    public static func bearing(from coordinates: Coordinates) -> QiblaResult {
        if distanceToKaaba(from: coordinates) < nearKaabaThresholdMeters {
            return .nearKaaba
        }
        let phi1 = radians(coordinates.latitude)
        let phi2 = radians(kaaba.latitude)
        let deltaLambda = radians(kaaba.longitude - coordinates.longitude)

        let y = sin(deltaLambda) * cos(phi2)
        let x = cos(phi1) * sin(phi2) - sin(phi1) * cos(phi2) * cos(deltaLambda)
        let theta = atan2(y, x)
        guard theta.isFinite else { return .bearing(0) }
        return .bearing(normalize(degrees(theta)))
    }

    /// Kâbe'ye haversine mesafesi (metre). (K-FR-003)
    public static func distanceToKaaba(from coordinates: Coordinates) -> Double {
        let phi1 = radians(coordinates.latitude)
        let phi2 = radians(kaaba.latitude)
        let dPhi = phi2 - phi1
        let dLambda = radians(kaaba.longitude - coordinates.longitude)
        let a = sin(dPhi / 2) * sin(dPhi / 2) + cos(phi1) * cos(phi2) * sin(dLambda / 2) * sin(dLambda / 2)
        let c = 2 * atan2(sqrt(a), sqrt(max(0, 1 - a)))
        return earthRadiusMeters * c
    }

    /// Ekrandaki kıble oku açısı: kıble − cihaz başlığı, (−180, 180] aralığında; + = sağ. (K-FR-011)
    public static func relativeAngle(qibla: Double, heading: Double) -> Double {
        var value = (qibla - heading).truncatingRemainder(dividingBy: 360)
        if value <= -180 { value += 360 }
        if value > 180 { value -= 360 }
        return value
    }

    /// Açıyı [0, 360) aralığına indirger.
    public static func normalize(_ degrees: Double) -> Double {
        var value = degrees.truncatingRemainder(dividingBy: 360)
        if value < 0 { value += 360 }
        if value >= 360 { value -= 360 }
        return value
    }

    static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
    static func degrees(_ radians: Double) -> Double { radians * 180 / .pi }
}
