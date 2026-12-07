import ActivityKit
import Foundation
import HuzurKit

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

        public var nextPrayerName: String { nextPrayer.displayName }

        /// Başlık: Ramazan'da "İftar"/"Sahur sonu", değilse vakit adı.
        public var targetName: String { ramadan?.label ?? nextPrayer.displayName }
        public var targetDate: Date { ramadan?.targetDate ?? nextPrayerDate }
        public var progressStart: Date? { ramadan == nil ? currentPrayerDate : ramadan?.intervalStart }

        public init(
            locationName: String,
            nextPrayer: Prayer,
            nextPrayerDate: Date,
            currentPrayer: Prayer? = nil,
            currentPrayerDate: Date? = nil,
            verseSnippet: String,
            verseReference: String,
            ramadan: RamadanDisplay? = nil
        ) {
            self.locationName = locationName
            self.nextPrayer = nextPrayer
            self.nextPrayerDate = nextPrayerDate
            self.currentPrayer = currentPrayer
            self.currentPrayerDate = currentPrayerDate
            self.verseSnippet = verseSnippet
            self.verseReference = verseReference
            self.ramadan = ramadan
        }
    }

    public init() {}
}
