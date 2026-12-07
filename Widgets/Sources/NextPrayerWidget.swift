import HuzurKit
import SwiftUI
import WidgetKit

/// Kilit ekranı (inline, circular, rectangular) ve ana ekran (small) sıradaki vakit widget'ı. (UX-FR-011, UX-FR-030, UX-FR-031, UX-FR-034, UX-FR-044)
struct NextPrayerWidget: Widget {
    let kind = "NextPrayerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerTimelineProvider()) { entry in
            NextPrayerWidgetView(entry: entry)
        }
        .configurationDisplayName("Sıradaki vakit")
        .description("Sıradaki namaz vaktini ve ne kadar kaldığını gösterir.")
        .supportedFamilies([
            .accessoryInline,
            .accessoryCircular,
            .accessoryRectangular,
            .systemSmall,
        ])
    }
}

struct NextPrayerWidgetView: View {
    @Environment(\.widgetFamily) private var environmentFamily
    /// Geliştirme önizleme galerisi için; widget içinde her zaman `nil`.
    var familyOverride: WidgetFamily? = nil
    private var family: WidgetFamily { familyOverride ?? environmentFamily }
    @Environment(\.colorScheme) private var colorScheme
    let entry: PrayerTimelineEntry

    private var atmosphere: Atmosphere {
        entry.hasLocation
            ? Atmosphere.forPrayer(entry.currentPrayer, colorScheme: colorScheme)
            : .onboarding
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                inlineView
            case .accessoryCircular:
                circularView
            case .accessoryRectangular:
                rectangularView
            default:
                smallView
            }
        }
        .widgetURL(WidgetDeepLink.nextPrayer)
        .containerBackground(for: .widget) {
            if family == .systemSmall {
                atmosphere.background
            } else {
                Color.clear
            }
        }
    }

    @ViewBuilder
    private var inlineView: some View {
        if entry.hasLocation,
           let nextPrayer = entry.nextPrayer,
           let nextDate = entry.nextPrayerDate {
            let clock = PrayerTimeFormat.clockString(for: nextDate, timeZone: entry.timeZone)
            Text(verbatim: "\(nextPrayer.displayName) \(clock)")
        } else {
            Text(WidgetCopy.emptyLocationInline)
        }
    }

    @ViewBuilder
    private var circularView: some View {
        if entry.hasLocation,
           let nextPrayer = entry.nextPrayer,
           let nextDate = entry.nextPrayerDate {
            if let currentDate = entry.currentPrayerDate, currentDate < nextDate {
                ProgressView(
                    timerInterval: currentDate...nextDate,
                    countsDown: false
                ) {
                    EmptyView()
                } currentValueLabel: {
                    Text(nextPrayer.displayName)
                        .font(.system(.caption2, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .progressViewStyle(.circular)
                .widgetAccentable()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(
                    Text(verbatim: "\(nextPrayer.displayName), \(PrayerTimeFormat.clockString(for: nextDate, timeZone: entry.timeZone))")
                )
            } else {
                let clock = PrayerTimeFormat.clockString(for: nextDate, timeZone: entry.timeZone)
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 1) {
                        Text(nextPrayer.displayName)
                            .font(.system(.caption2, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(clock)
                            .font(.caption2.weight(.light).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(4)
                }
                .accessibilityElement(children: .combine)
            }
        } else {
            ZStack {
                AccessoryWidgetBackground()
                Text(WidgetCopy.emptyLocationShort)
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                    .padding(4)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(WidgetCopy.emptyLocation)
        }
    }

    @ViewBuilder
    private var rectangularView: some View {
        if entry.hasLocation,
           let nextPrayer = entry.nextPrayer,
           let nextDate = entry.nextPrayerDate,
           let locationName = entry.locationName {
            let clock = PrayerTimeFormat.clockString(for: nextDate, timeZone: entry.timeZone)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(nextPrayer.displayName)
                        .font(.system(.headline))
                        .widgetAccentable()
                        .lineLimit(1)
                    Text(clock)
                        .font(.headline.weight(.light).monospacedDigit())
                        .lineLimit(1)
                }

                WidgetRemainingText.view(to: nextDate)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(locationName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(WidgetCopy.appName)
                    .font(.system(.subheadline, weight: .semibold))
                    .widgetAccentable()
                Text(WidgetCopy.emptyLocation)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private var smallView: some View {
        if entry.hasLocation,
           let nextPrayer = entry.nextPrayer,
           let nextDate = entry.nextPrayerDate,
           let locationName = entry.locationName {
            let clock = PrayerTimeFormat.clockString(for: nextDate, timeZone: entry.timeZone)
            VStack(alignment: .leading, spacing: 0) {
                Text(locationName)
                    .font(.caption)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                VStack(alignment: .leading, spacing: 0) {
                    Text(nextPrayer.displayName)
                        .font(.system(.title3))
                        .foregroundStyle(atmosphere.ink)
                        .lineLimit(1)

                    Text(clock)
                        .font(.system(size: 40, weight: .light).monospacedDigit())
                        .foregroundStyle(atmosphere.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    WidgetRemainingText.view(to: nextDate)
                        .font(.caption)
                        .foregroundStyle(atmosphere.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text(WidgetCopy.appName)
                    .font(.system(.caption))
                    .foregroundStyle(atmosphere.inkSecondary)

                Spacer(minLength: 4)

                Text(WidgetCopy.emptyLocation)
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.ink)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}
