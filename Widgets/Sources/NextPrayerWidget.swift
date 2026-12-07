import HuzurKit
import SwiftUI
import WidgetKit

/// Kilit ekranı (inline, circular, rectangular) ve ana ekran (small) sonraki vakit widget'ı. (T-030, T-031, FR-040…FR-042)
struct NextPrayerWidget: Widget {
    let kind = "NextPrayerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerTimelineProvider()) { entry in
            NextPrayerWidgetView(entry: entry)
        }
        .configurationDisplayName("Sonraki Vakit")
        .description("Sonraki namaz vaktini ve canlı geri sayımı gösterir.")
        .supportedFamilies([
            .accessoryInline,
            .accessoryCircular,
            .accessoryRectangular,
            .systemSmall,
        ])
    }
}

private struct NextPrayerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PrayerTimelineEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            inlineView
        case .accessoryCircular:
            circularView
                .containerBackground(.fill.tertiary, for: .widget)
        case .accessoryRectangular:
            rectangularView
                .containerBackground(.fill.tertiary, for: .widget)
        default:
            smallView
                .containerBackground(.fill.tertiary, for: .widget)
        }
    }

    @ViewBuilder
    private var inlineView: some View {
        if let nextPrayer = entry.nextPrayer, let nextDate = entry.nextPrayerDate {
            let clock = PrayerTimeFormat.clockString(for: nextDate, timeZone: entry.timeZone)
            ViewThatFits {
                Label {
                    Text("\(nextPrayer.displayName) \(clock) · \(nextDate, style: .timer)")
                } icon: {
                    Image(systemName: nextPrayer.symbolName)
                }
                Label("\(nextPrayer.displayName) \(clock)", systemImage: nextPrayer.symbolName)
            }
        } else {
            Label("Huzur · Konum Seçin", systemImage: "moon.stars.fill")
        }
    }

    @ViewBuilder
    private var circularView: some View {
        if let nextPrayer = entry.nextPrayer, let nextDate = entry.nextPrayerDate {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: nextPrayer.symbolName)
                        .font(.caption2)
                    Text(nextPrayer.displayName)
                        .font(.system(size: 10, weight: .bold))
                        .lineLimit(1)
                    Text(nextDate, style: .timer)
                        .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.7)
                }
                .padding(4)
            }
        } else {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 2) {
                    Image(systemName: "moon.stars.fill")
                        .font(.caption)
                    Text("Huzur")
                        .font(.caption2.bold())
                }
            }
        }
    }

    @ViewBuilder
    private var rectangularView: some View {
        if let nextPrayer = entry.nextPrayer, let nextDate = entry.nextPrayerDate {
            let clock = PrayerTimeFormat.clockString(for: nextDate, timeZone: entry.timeZone)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: nextPrayer.symbolName)
                    Text(nextPrayer.displayName)
                        .fontWeight(.bold)
                    Spacer(minLength: 4)
                    Text(clock)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)

                Text(nextDate, style: .timer)
                    .font(.system(.headline, design: .rounded).monospacedDigit().bold())

                if let locationName = entry.locationName {
                    Text(locationName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Label("Huzur", systemImage: "moon.stars.fill")
                    .font(.subheadline.bold())
                Text("Konum seçmek için uygulamayı açın.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var smallView: some View {
        if let nextPrayer = entry.nextPrayer,
           let nextDate = entry.nextPrayerDate,
           let locationName = entry.locationName {
            let clock = PrayerTimeFormat.clockString(for: nextDate, timeZone: entry.timeZone)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "location.fill")
                        .font(.caption2)
                    Text(locationName)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                }
                .foregroundStyle(.secondary)

                Spacer(minLength: 2)

                HStack(spacing: 5) {
                    Image(systemName: nextPrayer.symbolName)
                        .foregroundStyle(Color.accentColor)
                    Text(nextPrayer.displayName)
                        .font(.headline)
                        .lineLimit(1)
                }

                Text(clock)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)

                Text(nextDate, style: .timer)
                    .font(.system(.title3, design: .rounded).monospacedDigit().bold())
                    .foregroundStyle(Color.accentColor)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "moon.stars.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text("Huzur")
                    .font(.headline)
                Text("Vakitler için şehir seçin.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}
