import Foundation
import HuzurKit
import SwiftUI

enum WidgetCopy {
    static let appName = "Huzur"
    static let emptyLocation = "Şehrinizi seçmek için dokunun"
    static let emptyLocationInline = "Huzur · Şehir seçin"
    static let emptyLocationShort = "Şehir seçin"

    static let nextShortLabel = "Sıradaki"

    static let dailyVerseTitle = "Günün ayeti"
    static let dailyVerseReadMore = "Okumak için dokunun"
    static let dailyVerseEmpty = "Günün ayeti için Huzur'u açın"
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
