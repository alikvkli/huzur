import HuzurKit
import SwiftUI
import WidgetKit

/// Ana ekran orta boy (6 vakit + günün ayeti) ve kilit ekranı dikdörtgen ayet widget'ı. (T-031, FR-041)
struct DailyVerseWidget: Widget {
    let kind = "DailyVerseWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerTimelineProvider()) { entry in
            DailyVerseWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Vakitler ve Günün Ayeti")
        .description("Altı namaz vaktini ve günün doğrulanmış ayetini bir arada gösterir.")
        .supportedFamilies([
            .systemMedium,
            .accessoryRectangular,
        ])
    }
}

private struct DailyVerseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PrayerTimelineEntry

    var body: some View {
        switch family {
        case .accessoryRectangular:
            rectangularVerseView
        default:
            mediumView
        }
    }

    private var rectangularVerseView: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let verse = entry.verse {
                HStack(spacing: 4) {
                    Image(systemName: "book.closed.fill")
                    Text(verse.reference)
                        .fontWeight(.semibold)
                }
                .font(.caption2)

                Text(verse.text)
                    .font(.caption2)
                    .lineLimit(3)
                    .foregroundStyle(.primary)
            } else {
                Label("Günün Ayeti", systemImage: "book.closed.fill")
                    .font(.caption.bold())
                Text("Huzur'u açarak günlük içeriği görüntüleyin.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 8) {
            headerRow
            verseBlock
            Spacer(minLength: 2)
            prayerStrip
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var headerRow: some View {
        HStack(spacing: 6) {
            if let locationName = entry.locationName {
                Label(locationName, systemImage: "location.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Label("Huzur", systemImage: "moon.stars.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }

            Spacer(minLength: 4)

            if let nextPrayer = entry.nextPrayer, let nextDate = entry.nextPrayerDate {
                HStack(spacing: 4) {
                    Text(nextPrayer.displayName)
                        .font(.caption.weight(.bold))
                    Text(nextDate, style: .timer)
                        .font(.caption.monospacedDigit().weight(.semibold))
                }
                .foregroundStyle(Color.accentColor)
            } else {
                Text("Konum seçin")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var verseBlock: some View {
        if let verse = entry.verse {
            VStack(alignment: .leading, spacing: 2) {
                Text(verse.text)
                    .font(.caption)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("— \(verse.reference)")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var prayerStrip: some View {
        if let dayTimes = entry.dayTimes {
            HStack(spacing: 4) {
                ForEach(dayTimes.ordered, id: \.prayer) { item in
                    let isHighlighted = entry.currentPrayer == item.prayer
                    VStack(spacing: 2) {
                        Text(shortPrayerName(item.prayer))
                            .font(.system(size: 10, weight: isHighlighted ? .bold : .medium))
                            .foregroundStyle(isHighlighted ? Color.accentColor : .secondary)
                            .lineLimit(1)
                        Text(PrayerTimeFormat.clockString(for: item.date, timeZone: entry.timeZone))
                            .font(.system(size: 11, weight: isHighlighted ? .bold : .regular).monospacedDigit())
                            .foregroundStyle(isHighlighted ? Color.accentColor : .primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(
                        isHighlighted ? Color.accentColor.opacity(0.14) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                }
            }
        } else {
            Text("Altı vakti görmek için uygulamadan şehir seçin.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func shortPrayerName(_ prayer: Prayer) -> String {
        prayer.displayName
    }
}
