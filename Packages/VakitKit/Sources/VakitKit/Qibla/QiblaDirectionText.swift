import Foundation

/// Kullanıcıya gösterilen ve VoiceOver'da okunan dönüş talimatı. (K-FR-023, K-FR-040)
public enum QiblaTurn: Sendable, Equatable {
    /// Kıbleye dönük (histerezisli durum, `AlignmentTracker`).
    case aligned
    /// Sağa dönülmeli; en yakın tam derece, en az 1.
    case right(degrees: Int)
    /// Sola dönülmeli; en yakın tam derece, en az 1.
    case left(degrees: Int)
    /// Kıbleye yakın görünüyor ama pusula güvenilmez; önce pusula ayarlanmalı. (K-FR-022)
    case calibrate

    public init(relative: Double, isAligned: Bool, accuracy: HeadingAccuracy = .good) {
        if isAligned {
            self = .aligned
            return
        }
        let angle = Qibla.relativeAngle(qibla: relative, heading: 0)
        if accuracy == .unreliable, abs(angle) <= AlignmentTracker.enterThreshold {
            self = .calibrate
            return
        }
        let degrees = max(1, Int(abs(angle).rounded()))
        self = angle < 0 ? .left(degrees: degrees) : .right(degrees: degrees)
    }
}

public enum QiblaAnnouncement {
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
