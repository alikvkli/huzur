import Foundation

/// VoiceOver için kıble yön tarifi. (K-FR-040)
public enum QiblaDirection: Sendable, Equatable {
    /// |açı| ≤ 5°
    case facing
    /// Sağda; derece en yakın 5°'e yuvarlanmıştır.
    case right(degrees: Int)
    /// Solda; derece en yakın 5°'e yuvarlanmıştır.
    case left(degrees: Int)
    /// |açı| > 135°
    case behind

    public init(relative: Double) {
        let angle = Qibla.relativeAngle(qibla: relative, heading: 0)
        let magnitude = abs(angle)
        if magnitude <= AlignmentTracker.enterThreshold {
            self = .facing
        } else if magnitude > 135 {
            self = .behind
        } else {
            let rounded = Int((magnitude / 5).rounded()) * 5
            self = angle > 0 ? .right(degrees: rounded) : .left(degrees: rounded)
        }
    }
}

public enum QiblaDirectionText {
    /// Türkçe tarif metni. Uygulama aynı metinleri String Catalog'dan `QiblaDirection` ile üretir.
    public static func describe(relative: Double) -> String {
        switch QiblaDirection(relative: relative) {
        case .facing: "Kıbleye dönüksünüz"
        case let .right(degrees): "Kıble sağınızda, \(degrees) derece"
        case let .left(degrees): "Kıble solunuzda, \(degrees) derece"
        case .behind: "Kıble arkanızda"
        }
    }

    /// 10°'lik dilim indeksi; duyuru yalnızca dilim değişince yapılır. (K-FR-040)
    public static func bucket(relative: Double) -> Int {
        Int((Qibla.relativeAngle(qibla: relative, heading: 0) / 10).rounded(.down))
    }
}

/// Dilim değişikliği duyurularını en sık 2 sn'de bire sınırlar. (K-FR-040)
public struct AnnouncementThrottle: Sendable {
    public let minimumInterval: TimeInterval
    private var lastBucket: Int?
    private var lastDate: Date?

    public init(minimumInterval: TimeInterval = 2) {
        self.minimumInterval = minimumInterval
    }

    public mutating func shouldAnnounce(bucket: Int, at date: Date) -> Bool {
        if bucket == lastBucket { return false }
        if let lastDate, date.timeIntervalSince(lastDate) < minimumInterval { return false }
        lastBucket = bucket
        lastDate = date
        return true
    }

    public mutating func reset() {
        lastBucket = nil
        lastDate = nil
    }
}
