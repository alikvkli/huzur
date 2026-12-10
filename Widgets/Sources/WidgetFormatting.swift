import Foundation
import HuzurKit
import SwiftUI

struct WidgetContentPlaceholder: View {
    var body: some View {
        Text("İçerik bekleniyor")
            .font(HuzurFont.heroLabel)
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
    }
}

enum WidgetCopy {
    static var appName: String { PanelText.string("Huzur") }
    static var emptyLocation: String { PanelText.string("Şehrinizi seçmek için dokunun") }
    static var emptyLocationInline: String { PanelText.string("Huzur · Şehir seçin") }
    static var emptyLocationShort: String { PanelText.string("Şehir seçin") }

    static var nextShortLabel: String { PanelText.string("Sıradaki") }

    static var dailyVerseTitle: String { PanelText.string("Günün ayeti") }
    static var dailyVerseReadMore: String { PanelText.string("Okumak için dokunun") }
    static var dailyVerseEmpty: String { PanelText.string("Günün ayeti için Huzur'u açın") }

    /// Bir vakit satırının VoiceOver etiketi: "Öğle, 13:05, sıradaki vakit".
    static func rowAccessibilityLabel(prayer: Prayer, clock: String, isNext: Bool, isPast: Bool) -> String {
        if isNext {
            return PanelText.string("\(prayer.displayName), \(clock), sıradaki vakit", arguments: [.text("\(prayer.displayName)"), .text("\(clock)")])
        }
        if isPast {
            return PanelText.string("\(prayer.displayName), \(clock), geçti", arguments: [.text("\(prayer.displayName)"), .text("\(clock)")])
        }
        return PanelText.string("\(prayer.displayName), \(clock)", arguments: [.text("\(prayer.displayName)"), .text("\(clock)")])
    }
}

enum WidgetDeepLink {
    static let nextPrayer = URL(string: "huzur://next-prayer")
    static let dayTimes = URL(string: "huzur://day-times")
    static let dailyVerse = URL(string: "huzur://daily-verse")
}

#if DEBUG
extension EnvironmentValues {
    /// Yalnızca `WidgetGalleryView` içinde kalan süre ve ilerleme çubuklarını örnek anına sabitlemek için kullanılır.
    @Entry var widgetPreviewDate: Date? = nil
}
#endif

enum WidgetRemainingText {
    private static let turkishLocale = Locale(identifier: "tr_TR")

    /// Saniyesiz, kendi kendine güncellenen iOS 18 `SystemFormatStyle.DateReference` kalan süre görünümü. (UX-FR-011)
    @MainActor
    @ViewBuilder
    static func view(to targetDate: Date) -> some View {
        #if DEBUG
        PreviewAwareRemainingText(targetDate: targetDate)
        #else
        liveText(to: targetDate)
        #endif
    }

    fileprivate static func liveText(to targetDate: Date) -> Text {
        Text(
            TimeDataSource<Date>.currentDate,
            format: .reference(to: targetDate, allowedFields: [.hour, .minute])
                .locale(turkishLocale)
        )
    }

    #if DEBUG
    private struct PreviewAwareRemainingText: View {
        @Environment(\.widgetPreviewDate) private var previewDate
        let targetDate: Date

        var body: some View {
            if let previewDate {
                Text(
                    previewDate,
                    format: .reference(to: targetDate, allowedFields: [.hour, .minute])
                        .locale(WidgetRemainingText.turkishLocale)
                )
            } else {
                WidgetRemainingText.liveText(to: targetDate)
            }
        }
    }
    #endif

    /// `WidgetGalleryView` içinde örnek anındaki doğrusal ilerleme oranını, gerçek Live Activity'de ise `timerInterval` çubuğunu çizer.
    @MainActor
    @ViewBuilder
    static func linearIntervalProgress(from start: Date, to end: Date) -> some View {
        #if DEBUG
        PreviewAwareLinearProgress(start: start, end: end)
        #else
        ProgressView(
            timerInterval: start...end,
            countsDown: false,
            label: { EmptyView() },
            currentValueLabel: { EmptyView() }
        )
        .progressViewStyle(.linear)
        #endif
    }

    /// `WidgetGalleryView` içinde kilit ekranı dairesel halkasını (`Gauge`), gerçek widget'ta ise `timerInterval` dairesel ilerlemesini çizer.
    @MainActor
    @ViewBuilder
    static func circularIntervalProgress<CurrentValueLabel: View>(
        from start: Date,
        to end: Date,
        @ViewBuilder currentValueLabel: @escaping () -> CurrentValueLabel
    ) -> some View {
        #if DEBUG
        PreviewAwareCircularProgress(start: start, end: end, currentValueLabel: currentValueLabel)
        #else
        ProgressView(
            timerInterval: start...end,
            countsDown: false,
            label: { EmptyView() },
            currentValueLabel: currentValueLabel
        )
        .progressViewStyle(.circular)
        #endif
    }

    #if DEBUG
    private struct PreviewAwareLinearProgress: View {
        @Environment(\.widgetPreviewDate) private var previewDate
        let start: Date
        let end: Date

        var body: some View {
            if let previewDate {
                let total = max(1, end.timeIntervalSince(start))
                let elapsed = min(total, max(0, previewDate.timeIntervalSince(start)))
                ProgressView(value: elapsed, total: total)
                    .progressViewStyle(.linear)
            } else {
                ProgressView(
                    timerInterval: start...end,
                    countsDown: false,
                    label: { EmptyView() },
                    currentValueLabel: { EmptyView() }
                )
                .progressViewStyle(.linear)
            }
        }
    }

    private struct PreviewAwareCircularProgress<CurrentValueLabel: View>: View {
        @Environment(\.widgetPreviewDate) private var previewDate
        let start: Date
        let end: Date
        @ViewBuilder let currentValueLabel: () -> CurrentValueLabel

        var body: some View {
            if let previewDate {
                let total = max(1, end.timeIntervalSince(start))
                let elapsed = min(total, max(0, previewDate.timeIntervalSince(start)))
                Gauge(value: elapsed, in: 0...total) {
                    EmptyView()
                } currentValueLabel: {
                    currentValueLabel()
                }
                .gaugeStyle(.accessoryCircularCapacity)
            } else {
                ProgressView(
                    timerInterval: start...end,
                    countsDown: false,
                    label: { EmptyView() },
                    currentValueLabel: currentValueLabel
                )
                .progressViewStyle(.circular)
            }
        }
    }
    #endif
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
