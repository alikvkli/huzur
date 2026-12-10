import ActivityKit
import Foundation
import VakitKit

public struct PrayerActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var locationName: String
        public var nextPrayer: Prayer
        public var nextPrayerDate: Date
        public var currentPrayer: Prayer?
        public var currentPrayerDate: Date?
        public var verseSnippet: String
        public var verseReference: String
        /// Ramazan modu etkinse hedef; opsiyoneldir, eski etkinlik durumları `nil` ile çözülür. (RM-FR-023)
        public var ramadan: RamadanDisplay?
        /// Seçili şehrin saat dilimi; eski etkinlik durumlarında `nil` ise cihaz saat dilimine düşer.
        public var timeZoneIdentifier: String?

        public var nextPrayerName: String { nextPrayer.displayName }

        /// Başlık: Ramazan'da "İftar"/"Sahur sonu", değilse vakit adı.
        public var targetName: String { ramadan?.label ?? nextPrayer.displayName }
        public var targetDate: Date { ramadan?.targetDate ?? nextPrayerDate }
        public var progressStart: Date? { ramadan == nil ? currentPrayerDate : ramadan?.intervalStart }
        public var timeZone: TimeZone { timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? .current }

        public init(
            locationName: String,
            nextPrayer: Prayer,
            nextPrayerDate: Date,
            currentPrayer: Prayer? = nil,
            currentPrayerDate: Date? = nil,
            verseSnippet: String,
            verseReference: String,
            ramadan: RamadanDisplay? = nil,
            timeZoneIdentifier: String? = nil
        ) {
            self.locationName = locationName
            self.nextPrayer = nextPrayer
            self.nextPrayerDate = nextPrayerDate
            self.currentPrayer = currentPrayer
            self.currentPrayerDate = currentPrayerDate
            self.verseSnippet = verseSnippet
            self.verseReference = verseReference
            self.ramadan = ramadan
            self.timeZoneIdentifier = timeZoneIdentifier
        }
    }

    public init() {}
}
