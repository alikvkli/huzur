import VakitKit
import SwiftUI
import WidgetKit

/// Ana ekran orta boy "Bugünün vakitleri" widget'ı: solda kahraman alanı, sağda 6 vakit listesi. (UX-FR-030, UX-FR-032, UX-FR-044)
struct DayTimesWidget: Widget {
    let kind = "DayTimesWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerTimelineProvider()) { entry in
            DayTimesWidgetView(entry: entry)
        }
        .configurationDisplayName(PanelText.string("Bugünün vakitleri"))
        .description(PanelText.string("Günün altı vaktini ve sıradakini gösterir."))
        .supportedFamilies([
            .systemMedium,
        ])
    }
}

struct DayTimesWidgetView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .largeTitle) private var clockSize: CGFloat = 34
    @ScaledMetric(relativeTo: .caption) private var rowSize: CGFloat = 12.5
    let entry: PrayerTimelineEntry

    private var atmosphere: Atmosphere {
        entry.hasLocation
            ? Atmosphere.forPrayer(entry.currentPrayer, colorScheme: colorScheme)
            : .onboarding
    }

    var body: some View {
        Group {
            if !entry.isContentReady {
                WidgetContentPlaceholder()
            } else if entry.hasLocation,
               let locationName = entry.locationName,
               let nextPrayer = entry.nextPrayer,
               let nextDate = entry.nextPrayerDate,
               let dayTimes = entry.dayTimes {
                populatedView(
                    locationName: locationName,
                    nextPrayer: nextPrayer,
                    nextDate: nextDate,
                    dayTimes: dayTimes
                )
            } else {
                emptyView
            }
        }
        .widgetURL(AppDeepLink.dayTimes.url)
        .containerBackground(for: .widget) {
            atmosphere.background
        }
    }

    private func populatedView(
        locationName: String,
        nextPrayer: Prayer,
        nextDate: Date,
        dayTimes: DayPrayerTimes
    ) -> some View {
        let nextClock = PrayerTimeFormat.clockString(for: nextDate, timeZone: entry.timeZone)

        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text(locationName)
                    .font(.caption)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .lineLimit(1)

                Spacer(minLength: 2)

                Text(WidgetCopy.nextShortLabel)
                    .font(.caption)
                    .foregroundStyle(atmosphere.inkSecondary)

                Text(nextPrayer.displayName)
                    .font(.system(.title3))
                    .foregroundStyle(atmosphere.ink)
                    .lineLimit(1)
                    .padding(.top, 1)

                Text(nextClock)
                    .font(.system(size: clockSize, weight: .light).monospacedDigit())
                    .foregroundStyle(atmosphere.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                WidgetRemainingText.view(to: nextDate)
                    .font(.caption)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .padding(.top, 1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            Rectangle()
                .fill(atmosphere.separator)
                .frame(width: 0.5)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                ForEach(dayTimes.ordered, id: \.prayer) { item in
                    // Vurgu, soldaki "Sıradaki" başlığıyla aynı vakitte olmalı; içinde bulunulan vakit geçmiş sayılır.
                    let isCurrent = entry.nextPrayer == item.prayer
                    let isPast = item.date <= entry.date && !isCurrent
                    let rowClock = PrayerTimeFormat.clockString(for: item.date, timeZone: entry.timeZone)

                    HStack(spacing: 6) {
                        Rectangle()
                            .fill(isCurrent ? atmosphere.accent : Color.clear)
                            .frame(width: 3, height: 12)
                            .accessibilityHidden(true)

                        Text(item.prayer.displayName)
                            .font(.system(size: rowSize, weight: isCurrent ? .semibold : .regular))
                            .foregroundStyle(atmosphere.ink)
                            .lineLimit(1)

                        Spacer(minLength: 6)

                        Text(rowClock)
                            .font(.system(size: rowSize, weight: isCurrent ? .semibold : .light).monospacedDigit())
                            .foregroundStyle(atmosphere.ink)
                            .lineLimit(1)
                    }
                    .opacity(isPast ? 0.5 : 1.0)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(
                        WidgetCopy.rowAccessibilityLabel(prayer: item.prayer, clock: rowClock, isNext: isCurrent, isPast: isPast)
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyView: some View {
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
