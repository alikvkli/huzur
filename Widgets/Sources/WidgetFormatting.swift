import Foundation
import HuzurKit
import SwiftUI

enum WidgetCopy {
    static var appName: String { String(localized: "Huzur") }
    static var emptyLocation: String { String(localized: "Şehrinizi seçmek için dokunun") }
    static var emptyLocationInline: String { String(localized: "Huzur · Şehir seçin") }
    static var emptyLocationShort: String { String(localized: "Şehir seçin") }

    static var nextShortLabel: String { String(localized: "Sıradaki") }

    static var dailyVerseTitle: String { String(localized: "Günün ayeti") }
    static var dailyVerseReadMore: String { String(localized: "Okumak için dokunun") }
    static var dailyVerseEmpty: String { String(localized: "Günün ayeti için Huzur'u açın") }

    /// Bir vakit satırının VoiceOver etiketi: "Öğle, 13:05, sıradaki vakit".
    static func rowAccessibilityLabel(prayer: Prayer, clock: String, isNext: Bool, isPast: Bool) -> String {
        if isNext {
            return String(localized: "\(prayer.displayName), \(clock), sıradaki vakit")
        }
        if isPast {
            return String(localized: "\(prayer.displayName), \(clock), geçti")
        }
        return "\(prayer.displayName), \(clock)"
    }
}

enum WidgetDeepLink {
    static let nextPrayer = URL(string: "huzur://next-prayer")
    static let dayTimes = URL(string: "huzur://day-times")
    static let dailyVerse = URL(string: "huzur://daily-verse")
}

enum WidgetRemainingText {
    private static let turkishLocale = Locale(identifier: "tr_TR")

    /// Saniyesiz, kendi kendine güncellenen iOS 18 `SystemFormatStyle.DateReference` kalan süre görünümü. (UX-FR-011)
    static func view(to targetDate: Date) -> Text {
        Text(
            TimeDataSource<Date>.currentDate,
            format: .reference(to: targetDate, allowedFields: [.hour, .minute])
                .locale(turkishLocale)
        )
    }
}

extension Prayer {
    /// Bir önceki vakit (`nextPrayer`'dan içinde bulunulan vakti türetmek için).
    var predecessor: Prayer {
        switch self {
        case .imsak: .yatsi
        case .gunes: .imsak
        case .ogle: .gunes
        case .ikindi: .ogle
        case .aksam: .ikindi
        case .yatsi: .aksam
        }
    }
}
