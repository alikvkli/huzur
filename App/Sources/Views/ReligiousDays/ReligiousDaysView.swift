import VakitKit
import SwiftUI

struct ReligiousDaysView: View {
    let model: AppModel
    let atmosphere: Atmosphere
    let openGreetings: (String) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3) private var dateColumnWidth = 38.0

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = AppClock.adjust(context.date)
            if let calendar = model.remote.religiousDaysCalendar(at: now), !calendar.entries.isEmpty {
                let feed = model.remote.flags.greetings ? GreetingFeed(bundle: model.remote.greetings, now: now) : nil
                calendarList(calendar, feed: feed)
                    .navigationTitle(PanelText.string("Dini günler"))
                    .navigationBarTitleDisplayMode(.large)
            } else {
                Text(PanelText.string("Yaklaşan dini gün bilgisi henüz yok."))
                    .font(VakitFont.rowName)
                    .multilineTextAlignment(.center)
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .navigationBarTitleDisplayMode(.inline)
                    .accessibilityIdentifier("religiousDays.empty")
            }
        }
        .foregroundStyle(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .replayScreen("/religious-days")
    }

    private func calendarList(_ calendar: ReligiousDaysCalendar, feed: GreetingFeed?) -> some View {
        let months = Dictionary(grouping: calendar.entries) {
            CivilDate(year: $0.visibleDate.year, month: $0.visibleDate.month, day: 1)
        }
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Text(calendar.hijriDate(for: calendar.today))
                    .font(VakitFont.rowName)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .accessibilityIdentifier("religiousDays.todayHijri")

                ForEach(months.keys.sorted(), id: \.self) { month in
                    Text(format(month, as: "MMMM yyyy"))
                        .font(VakitFont.sectionLabel.weight(.medium))
                        .foregroundStyle(atmosphere.inkSecondary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 24)
                        .padding(.bottom, 6)
                    ForEach(months[month, default: []]) { entry in
                        dayRow(entry, calendar: calendar, feed: feed)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .accessibilityIdentifier("religiousDays.list")
    }

    private func dayRow(
        _ entry: ReligiousDaysCalendar.Entry, calendar: ReligiousDaysCalendar, feed: GreetingFeed?
    ) -> some View {
        let near = entry.daysUntil <= 7
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        return layout {
            VStack(spacing: 2) {
                Text(entry.visibleDate.day, format: .number)
                    .font(VakitFont.verse.weight(.semibold).monospacedDigit())
                Text(format(entry.visibleDate, as: "EEE"))
                    .font(VakitFont.reference)
                    .foregroundStyle(atmosphere.inkSecondary)
            }
            .frame(minWidth: dateColumnWidth)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(format(entry.visibleDate, as: "d MMMM EEEE"))

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.item.name)
                    .font(VakitFont.rowName.weight(.medium))
                Text(calendar.hijriDateLine(for: entry))
                    .font(VakitFont.reference)
                    .foregroundStyle(atmosphere.inkSecondary)
                if let category = greetingCategory(for: entry, feed: feed) {
                    Button(PanelText.string("Tebrik gönder")) { openGreetings(category) }
                        .buttonStyle(.plain)
                        .font(VakitFont.rowName.weight(.medium))
                        .foregroundStyle(atmosphere.accent)
                        .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            let remaining = entry.daysUntil > 1
                ? PanelText.string(entry.remainingLabel, arguments: [.integer(entry.daysUntil)])
                : PanelText.string(entry.remainingLabel)
            Text(remaining)
                .font(VakitFont.remaining.weight(near ? .semibold : .regular).monospacedDigit())
                .foregroundStyle(near ? atmosphere.ink : atmosphere.inkSecondary)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 11)
        .background {
            if near {
                RoundedRectangle(cornerRadius: 16)
                    .fill(atmosphere.ink.opacity(0.07))
            }
        }
        .overlay(alignment: .top) {
            if !near {
                Rectangle()
                    .fill(atmosphere.separator)
                    .frame(height: 0.5)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, near ? 2 : 0)
    }

    private func greetingCategory(for entry: ReligiousDaysCalendar.Entry, feed: GreetingFeed?) -> String? {
        guard entry.daysUntil <= 3, let category = entry.item.greetingCategory, let feed,
              feed.categories.contains(where: { $0.key == category }), !feed.items(.category(category)).isEmpty
        else { return nil }
        return category
    }

    private func format(_ date: CivilDate, as format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.timeZone = ReligiousDaysCalendar.timeZone
        formatter.dateFormat = format
        return formatter.string(from: date.noon(in: formatter.timeZone))
    }
}
