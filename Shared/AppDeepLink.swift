import Foundation

enum AppDeepLink: String {
    case nextPrayer = "next-prayer"
    case dayTimes = "day-times"
    case dailyVerse = "daily-verse"
    case dhikr

    var url: URL? {
        URL(string: "vakit://\(rawValue)")
    }

    init?(url: URL) {
        guard url.scheme == "vakit", let host = url.host else { return nil }
        self.init(rawValue: host)
    }
}
