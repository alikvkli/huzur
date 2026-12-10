import VakitKit
import SwiftUI
import WidgetKit

/// Ana ekran orta boy ve kilit ekranı dikdörtgen "Günün ayeti" widget'ı; ayet metnini asla kesmez. (UX-FR-030, UX-FR-033, UX-FR-041)
struct DailyVerseWidget: Widget {
    let kind = "DailyVerseWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerTimelineProvider()) { entry in
            DailyVerseWidgetView(entry: entry)
        }
        .configurationDisplayName(PanelText.string("Günün ayeti"))
        .description(PanelText.string("Her gün bir ayet, meali ve künyesiyle."))
        .supportedFamilies([
            .systemMedium,
            .accessoryRectangular,
        ])
    }
}

struct DailyVerseWidgetView: View {
    private static let mediumMaxCharacters = 150
    private static let rectangularMaxCharacters = 70

    @Environment(\.widgetFamily) private var environmentFamily
    /// Geliştirme önizleme galerisi için; widget içinde her zaman `nil`.
    var familyOverride: WidgetFamily? = nil
    private var family: WidgetFamily { familyOverride ?? environmentFamily }
    @Environment(\.colorScheme) private var colorScheme
    let entry: PrayerTimelineEntry

    private var atmosphere: Atmosphere {
        if entry.verse == nil {
            return .onboarding
        }
        return Atmosphere.forPrayer(entry.currentPrayer, colorScheme: colorScheme)
    }

    var body: some View {
        Group {
            if !entry.isContentReady {
                WidgetContentPlaceholder()
            } else {
                switch family {
                case .accessoryRectangular:
                    rectangularView
                default:
                    mediumView
                }
            }
        }
        .widgetURL(AppDeepLink.dailyVerse.url)
        .containerBackground(for: .widget) {
            if family == .systemMedium {
                atmosphere.background
            } else {
                Color.clear
            }
        }
    }

    @ViewBuilder
    private var mediumView: some View {
        if let verse = entry.verse {
            if verse.fits(maxCharacters: Self.mediumMaxCharacters) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(WidgetCopy.dailyVerseTitle)
                        .font(.caption)
                        .foregroundStyle(atmosphere.inkSecondary)

                    Spacer(minLength: 0)

                    Text(verse.text)
                        .font(.system(.subheadline))
                        .foregroundStyle(atmosphere.ink)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)

                    Text(verse.reference)
                        .font(.caption)
                        .foregroundStyle(atmosphere.inkSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    Text(WidgetCopy.dailyVerseTitle)
                        .font(.caption)
                        .foregroundStyle(atmosphere.inkSecondary)

                    Spacer(minLength: 4)

                    Text(verse.reference)
                        .font(.system(.title3))
                        .foregroundStyle(atmosphere.ink)

                    Text(WidgetCopy.dailyVerseReadMore)
                        .font(.caption)
                        .foregroundStyle(atmosphere.inkSecondary)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text(WidgetCopy.dailyVerseTitle)
                    .font(.caption)
                    .foregroundStyle(atmosphere.inkSecondary)

                Spacer(minLength: 4)

                Text(WidgetCopy.dailyVerseEmpty)
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.ink)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private var rectangularView: some View {
        if let verse = entry.verse {
            if verse.fits(maxCharacters: Self.rectangularMaxCharacters) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verse.text)
                        .font(.system(.caption2))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(verse.reference)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(WidgetCopy.dailyVerseTitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Text(verse.reference)
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(.primary)
                        .widgetAccentable()

                    Text(WidgetCopy.dailyVerseReadMore)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(WidgetCopy.dailyVerseTitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Text(WidgetCopy.dailyVerseEmpty)
                    .font(.caption)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}
