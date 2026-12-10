import Foundation

public enum AlignmentEvent: Sendable, Equatable {
    case entered
    case exited
}

/// Histerezisli hizalama durum makinesi: giriş ≤ 5°, çıkış > 8°. (K-FR-020…022)
public struct AlignmentTracker: Sendable {
    public static let enterThreshold: Double = 5
    public static let exitThreshold: Double = 8

    public private(set) var isAligned = false

    public init() {}

    /// Göreli açı ve doğruluğa göre durumu günceller; yalnızca durum değişince olay döner.
    /// Doğruluk güvenilmezken hizalı durum gösterilmez. (K-FR-022)
    public mutating func update(relative: Double, accuracy: HeadingAccuracy) -> AlignmentEvent? {
        let magnitude = abs(Qibla.relativeAngle(qibla: relative, heading: 0))
        if accuracy == .unreliable {
            guard isAligned else { return nil }
            isAligned = false
            return .exited
        }
        if isAligned {
            guard magnitude > Self.exitThreshold else { return nil }
            isAligned = false
            return .exited
        } else {
            guard magnitude <= Self.enterThreshold else { return nil }
            isAligned = true
            return .entered
        }
    }

    public mutating func reset() {
        isAligned = false
    }
}
