import Foundation

/// Pusula doğruluğu düzeyi. (K-FR-012)
public enum HeadingAccuracy: Sendable, Equatable {
    /// ≤ 15°
    case good
    /// 15°–30°
    case weak
    /// > 30° veya negatif (geçersiz)
    case unreliable

    /// `CLHeading.headingAccuracy` değerini (derece) sınıflandırır.
    public static func classify(_ degrees: Double) -> HeadingAccuracy {
        guard degrees.isFinite, degrees >= 0 else { return .unreliable }
        if degrees <= 15 { return .good }
        if degrees <= 30 { return .weak }
        return .unreliable
    }

    /// Kalibrasyon ipucu gösterilmeli mi. (K-FR-012)
    public var needsCalibrationHint: Bool {
        self != .good
    }
}
