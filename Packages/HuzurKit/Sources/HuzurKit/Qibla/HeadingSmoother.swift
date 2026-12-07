import Foundation

/// Dairesel düşük geçiren filtre: sin/cos bileşenleri üzerinden üstel ortalama. (K-FR-015)
/// 359° → 1° geçişi sıçrama yapmaz.
public struct HeadingSmoother: Sendable {
    public let alpha: Double
    private var sinComponent: Double?
    private var cosComponent: Double?

    public init(alpha: Double = 0.2) {
        self.alpha = alpha
    }

    /// Yeni başlığı ekler ve yumuşatılmış başlığı [0, 360) aralığında döner.
    public mutating func add(_ heading: Double) -> Double {
        let radians = Qibla.radians(heading)
        let s = sin(radians)
        let c = cos(radians)
        if let prevS = sinComponent, let prevC = cosComponent {
            sinComponent = prevS + alpha * (s - prevS)
            cosComponent = prevC + alpha * (c - prevC)
        } else {
            sinComponent = s
            cosComponent = c
            return Qibla.normalize(heading)
        }
        return current ?? Qibla.normalize(heading)
    }

    /// Son yumuşatılmış başlık.
    public var current: Double? {
        guard let s = sinComponent, let c = cosComponent, s != 0 || c != 0 else { return nil }
        return Qibla.normalize(Qibla.degrees(atan2(s, c)))
    }

    public mutating func reset() {
        sinComponent = nil
        cosComponent = nil
    }
}
