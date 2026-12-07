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

        public var nextPrayerName: String { nextPrayer.displayName }

        public init(
            locationName: String,
            nextPrayer: Prayer,
            nextPrayerDate: Date,
            currentPrayer: Prayer? = nil,
            currentPrayerDate: Date? = nil,
            verseSnippet: String,
            verseReference: String
        ) {
            self.locationName = locationName
            self.nextPrayer = nextPrayer
            self.nextPrayerDate = nextPrayerDate
            self.currentPrayer = currentPrayer
            self.currentPrayerDate = currentPrayerDate
            self.verseSnippet = verseSnippet
            self.verseReference = verseReference
        }
    }

    public init() {}
}
