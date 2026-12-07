import HuzurKit
import SwiftUI

/// Ramazan'ın tüm günlerini tek listede gösteren kartsız imsakiye tablosu. (RM-FR-010…014, RM-NFR-002)
struct ImsakiyeView: View {
    let model: AppModel
    let period: RamadanPeriod
    var isModal = false

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dismiss) private var dismiss
    @State private var availableWidth: CGFloat = 0
    @State private var expandedDay: Int?

    private let copy = RamadanCopy.shipped
    private static let secondaryPrayers: [Prayer] = [.gunes, .ogle, .ikindi, .yatsi]

    private var timeZone: TimeZone { model.activeTimeZone }

    private var rows: [ImsakiyeRow] {
        guard let schedule = model.settings.safeSchedule() else { return [] }
        return Imsakiye.rows(for: period, schedule: schedule)
    }

    private var today: CivilDate { CivilDate(AppClock.now, timeZone: timeZone) }

    private var atmosphere: Atmosphere {
        Atmosphere.forPrayer(model.currentPrayer?.prayer, colorScheme: systemColorScheme)
    }

    /// RM-FR-011: dar ekranda ve büyük yazı boyutlarında yalnızca gün, tarih, İmsak ve Akşam görünür.
    /// Sekiz sütun "12 Şub Cum" tarihiyle kırpılmadan ancak ~410 pt'de sığar; telefon dikey düzeninde dar tablo kullanılır.
    private var isWide: Bool {
        dynamicTypeSize <= .large && availableWidth >= 410
    }

    var body: some View {
        let rows = rows
        let todayDay = period.dayNumber(of: today)

        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: []) {
                    header
                    separator
                    ForEach(rows) { row in
                        rowView(row, todayDay: todayDay)
                            .id(row.day)
                        separator
                    }
                    footer
                        .padding(.top, 16)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
            }
            .onAppear {
                // RM-FR-012: ekran açıldığında liste bugüne kaydırılır.
                if let todayDay {
                    proxy.scrollTo(todayDay, anchor: .center)
                }
            }
        }
        .foregroundStyle(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .navigationTitle("İmsakiye")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isModal {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: shareText(rows: rows)) {
                    Text("Paylaş")
                }
                .accessibilityIdentifier("imsakiye.share")
            }
        }
    }

    // MARK: Satırlar

    private var header: some View {
        HStack(spacing: 8) {
            Text("Gün").frame(width: dayColumnWidth, alignment: .leading)
            Text("Tarih").frame(maxWidth: .infinity, alignment: .leading)
            ForEach(visiblePrayers, id: \.self) { prayer in
                Text(verbatim: prayer.displayName)
                    .fontWeight(isEmphasized(prayer) ? .semibold : .regular)
                    .frame(width: timeColumnWidth, alignment: .trailing)
            }
        }
        .font(.caption)
        .foregroundStyle(atmosphere.inkSecondary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.leading, 11)
        .padding(.vertical, 10)
        .accessibilityHidden(true)
    }

    private func rowView(_ row: ImsakiyeRow, todayDay: Int?) -> some View {
        let isToday = row.day == todayDay
        let isPast = todayDay.map { row.day < $0 } ?? (period.end < today)
        let isExpanded = expandedDay == row.day

        return HStack(spacing: 8) {
            // RM-FR-012: bugünün satırı şu anki vakit göstergesiyle aynı 3pt accent çubukla işaretlenir.
            Rectangle()
                .fill(isToday ? atmosphere.accent : .clear)
                .frame(width: 3)
                .padding(.vertical, 6)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(verbatim: "\(row.day)")
                        .font(.subheadline.monospacedDigit())
                        .fontWeight(isToday ? .semibold : .regular)
                        .frame(width: dayColumnWidth, alignment: .leading)

                    Text(verbatim: shortDate(row.civilDate))
                        .font(.subheadline)
                        .fontWeight(isToday ? .semibold : .regular)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ForEach(visiblePrayers, id: \.self) { prayer in
                        timeText(row.times[prayer], emphasized: isEmphasized(prayer))
                            .frame(width: timeColumnWidth, alignment: .trailing)
                    }
                }

                if !isWide, isExpanded {
                    Text(verbatim: Self.secondaryPrayers
                        .map { "\($0.displayName) \(clock(row.times[$0]))" }
                        .joined(separator: " · "))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(atmosphere.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let special = row.specialDay, let line = copy.specialDayLine(special) {
                    Text(verbatim: line)
                        .font(.footnote)
                        .foregroundStyle(atmosphere.inkSecondary)
                }
            }
            .padding(.vertical, 10)
        }
        .frame(minHeight: 44)
        .opacity(isPast ? 0.5 : 1)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !isWide else { return }
            expandedDay = isExpanded ? nil : row.day
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibilityLabel(row, isToday: isToday)))
        .accessibilityAddTraits(isWide ? [] : .isButton)
        .accessibilityIdentifier("imsakiye.row.\(row.day)")
    }

    private func timeText(_ date: Date, emphasized: Bool) -> some View {
        // RM-FR-011: İmsak ve Akşam semibold + ink; diğerleri ikincil mürekkep. Vurgu ağırlıkla da verilir.
        Text(verbatim: clock(date))
            .font(.subheadline.monospacedDigit())
            .fontWeight(emphasized ? .semibold : .regular)
            .foregroundStyle(emphasized ? atmosphere.ink : atmosphere.inkSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            // RM-FR-013: "Diyanet · İstanbul".
            Text(verbatim: [model.settings.method.shortName, model.settings.location?.name]
                .compactMap { $0 }
                .joined(separator: " · "))
            if period.isEstimated {
                Text("Tarihler tahminidir")
            }
            if period.offsetDays != 0 {
                Text("Başlangıç \(abs(period.offsetDays)) gün kaydırıldı")
            }
        }
        .font(.footnote)
        .foregroundStyle(atmosphere.inkSecondary)
        .padding(.leading, 11)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("imsakiye.footer")
    }

    private var separator: some View {
        Rectangle()
            .fill(atmosphere.separator)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }

    // MARK: Yardımcılar

    private var visiblePrayers: [Prayer] {
        isWide ? Prayer.allCases : [.imsak, .aksam]
    }

    private func isEmphasized(_ prayer: Prayer) -> Bool {
        prayer == .imsak || prayer == .aksam
    }

    private var dayColumnWidth: CGFloat { isWide ? 22 : 32 }
    private var timeColumnWidth: CGFloat { isWide ? 40 : 60 }

    private func clock(_ date: Date) -> String {
        PrayerTimeFormat.clockString(for: date, timeZone: timeZone)
    }

    /// "12 Şub Cum"
    private func shortDate(_ day: CivilDate) -> String {
        Self.format(day, timeZone: timeZone, pattern: "d MMM EEE")
    }

    private static func format(_ day: CivilDate, timeZone: TimeZone, pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: day.noon(in: timeZone))
    }

    /// RM-NFR-002: "Ramazan'ın 12. günü, 23 Şubat Salı, İmsak 05:12, İftar 18:42" (+ ", bugün").
    private func accessibilityLabel(_ row: ImsakiyeRow, isToday: Bool) -> String {
        let dayPart = copy.dayLine(row.day) ?? String(localized: "Gün \(row.day)")
        var parts = [
            dayPart,
            Self.format(row.civilDate, timeZone: timeZone, pattern: "d MMMM EEEE"),
            "\(Prayer.imsak.displayName) \(clock(row.times[.imsak]))",
            "\(copy.targetLabel(.iftar)) \(clock(row.times[.aksam]))",
        ]
        if isWide {
            parts.insert(contentsOf: Self.secondaryPrayers.map { "\($0.displayName) \(clock(row.times[$0]))" }, at: 3)
        }
        if let special = row.specialDay, let line = copy.specialDayLine(special) {
            parts.append(line)
        }
        if isToday {
            parts.append(String(localized: "bugün"))
        }
        return parts.joined(separator: ", ")
    }

    /// RM-FR-014: düz metin tablo.
    private func shareText(rows: [ImsakiyeRow]) -> String {
        let place = [model.settings.method.shortName, model.settings.location?.name].compactMap { $0 }.joined(separator: " · ")
        var lines = [String(localized: "İmsakiye · \(place)")]
        lines.append((["Gün", "Tarih"] + Prayer.allCases.map(\.displayName)).joined(separator: "\t"))
        for row in rows {
            let times = Prayer.allCases.map { clock(row.times[$0]) }
            lines.append(([String(row.day), shortDate(row.civilDate)] + times).joined(separator: "\t"))
        }
        if period.isEstimated {
            lines.append(String(localized: "Tarihler tahminidir"))
        }
        return lines.joined(separator: "\n")
    }
}
