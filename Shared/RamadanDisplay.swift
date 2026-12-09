import Foundation
import HuzurKit

/// Widget ve Live Activity'de gösterilen Ramazan hedefi. Codable ve opsiyonel taşınır; eski etkinliklerle uyumludur. (RM-FR-022…024)
public struct RamadanDisplay: Codable, Hashable, Sendable {
    public var target: RamadanTargetKind
    public var targetDate: Date
    /// İlerleme çizgisinin başlangıcı (İmsak→Akşam ya da Akşam→İmsak).
    public var intervalStart: Date?
    public var dayNumber: Int
    private var localizedLabel: String?
    private var localizedDayLine: String?

    public init(target: RamadanTargetKind, targetDate: Date, intervalStart: Date?, dayNumber: Int) {
        self.target = target
        self.targetDate = targetDate
        self.intervalStart = intervalStart
        self.dayNumber = dayNumber
    }

    /// Geri sayım hedefi yoksa (Ramazan dışı ya da son iftardan sonra) `nil`.
    public init?(snapshot: RamadanSnapshot?, copy: RamadanCopy = .shipped) {
        guard let snapshot, let target = snapshot.target else { return nil }
        self.init(target: target.kind, targetDate: target.date, intervalStart: snapshot.intervalStart, dayNumber: snapshot.dayNumber)
        localizedLabel = copy.targetLabel(target.kind)
        localizedDayLine = copy.dayLine(snapshot.dayNumber)
    }

    /// "İftar" ya da "Sahur sonu" (onaysızken "İmsak"). (RM-FR-050)
    public var label: String { localizedLabel ?? RamadanCopy.shipped.targetLabel(target) }

    /// "Ramazan'ın 12. günü"; onaysızken `nil`. (RM-FR-024)
    public var dayLine: String? { localizedDayLine ?? RamadanCopy.shipped.dayLine(dayNumber) }

    /// VoiceOver ve kısa satırlar için: "İftar 18:42".
    public func clockLine(timeZone: TimeZone) -> String {
        "\(label) \(PrayerTimeFormat.clockString(for: targetDate, timeZone: timeZone))"
    }
}
