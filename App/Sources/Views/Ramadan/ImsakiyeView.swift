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

    private var copy: RamadanCopy { model.ramadanCopy }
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

    /// Gece atmosferlerinde (imsak, akşam, yatsı) sistem açık modda olsa bile zemin koyudur; navigasyon çubuğu koyu şema kullanır.
    private var effectiveColorScheme: ColorScheme {
        if systemColorScheme == .dark { return .dark }
        switch model.currentPrayer?.prayer ?? .yatsi {
        case .imsak, .aksam, .yatsi:
            return .dark
        case .gunes, .ogle, .ikindi:
            return .light
        }
    }

    private var isAccessibilityLayout: Bool {
        dynamicTypeSize.isAccessibilitySize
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
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: isAccessibilityLayout ? [] : [.sectionHeaders]) {
                    if isAccessibilityLayout {
                        ForEach(rows) { row in
                            rowView(row, todayDay: todayDay)
                                .id(row.day)
                            separator
                        }
                    } else {
                        Section {
                            ForEach(rows) { row in
                                rowView(row, todayDay: todayDay)
                                    .id(row.day)
                                separator
                            }
                        } header: {
                            VStack(spacing: 0) {
                                header
                                separator
                            }
                            .background(atmosphere.top)
                        }
                    }
                    footer
                        .padding(.top, 16)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
            }
            .task {
                // RM-FR-012: ekran açıldığında liste bugüne kaydırılır.
                // LazyVStack yüksek erişilebilirlik puntolarında ara satırları ilk geçişte ürettiği için ikinci hizalama yapılır.
                guard let todayDay else { return }
                proxy.scrollTo(todayDay, anchor: .center)
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else { return }
                proxy.scrollTo(todayDay, anchor: .center)
            }
        }
        .foregroundStyle(atmosphere.ink)
        .tint(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .toolbarColorScheme(effectiveColorScheme, for: .navigationBar)
        .environment(\.colorScheme, effectiveColorScheme)
        .navigationTitle(PanelText.string("İmsakiye"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isModal {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PanelText.string("Kapat")) { dismiss() }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: shareText(rows: rows)) {
                    Text(PanelText.string("Paylaş"))
                }
                .accessibilityIdentifier("imsakiye.share")
            }
        }
    }

    // MARK: Satırlar

    private var header: some View {
        HStack(spacing: 8) {
            Text(PanelText.string("Gün")).frame(width: dayColumnWidth, alignment: .leading)
            Text(PanelText.string("Tarih")).frame(maxWidth: .infinity, alignment: .leading)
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

        let content = HStack(spacing: 8) {
            // RM-FR-012: bugünün satırı şu anki vakit göstergesiyle aynı 3pt accent çubukla işaretlenir.
            Rectangle()
                .fill(isToday ? atmosphere.accent : .clear)
                .frame(width: 3)
                .padding(.vertical, 6)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: isAccessibilityLayout ? 8 : 4) {
                if isAccessibilityLayout {
                    accessibilityPrimaryContent(row, isToday: isToday)
                } else {
                    tabularPrimaryContent(row, isToday: isToday)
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
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 10)
        }
        .frame(minHeight: 44)
        .opacity(isPast ? 0.5 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)

        return Group {
            if isWide {
                content
            } else {
                Button {
                    expandedDay = isExpanded ? nil : row.day
                } label: {
                    content
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityLabel(Text(verbatim: accessibilityLabel(row, isToday: isToday, isExpanded: isExpanded)))
        .accessibilityIdentifier("imsakiye.row.\(row.day)")
    }

    private func tabularPrimaryContent(_ row: ImsakiyeRow, isToday: Bool) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: "\(row.day)")
                .font(.subheadline.monospacedDigit())
                .fontWeight(isToday ? .semibold : .regular)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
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
    }

    /// RM-NFR-002: AX1…AX5 boyutlarında sütunlar kırpılmadan alt alta dar düzene geçer.
    private func accessibilityPrimaryContent(_ row: ImsakiyeRow, isToday: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: "\(row.day) · \(shortDate(row.civilDate))")
                .font(.subheadline.monospacedDigit())
                .fontWeight(isToday ? .semibold : .regular)
                .fixedSize(horizontal: false, vertical: true)

            ForEach([Prayer.imsak, .aksam], id: \.self) { prayer in
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(verbatim: prayer.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(atmosphere.ink)
                        Spacer(minLength: 12)
                        Text(verbatim: clock(row.times[prayer]))
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(atmosphere.ink)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: prayer.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(atmosphere.ink)
                        Text(verbatim: clock(row.times[prayer]))
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(atmosphere.ink)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                Text(PanelText.string("Tarihler tahminidir"))
            }
            if period.offsetDays != 0 {
                Text(PanelText.string("Başlangıç \(abs(period.offsetDays)) gün kaydırıldı", arguments: [.integer(abs(period.offsetDays))]))
            }
        }
        .font(.footnote)
        .foregroundStyle(atmosphere.inkSecondary)
        .fixedSize(horizontal: false, vertical: true)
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

    private var dayColumnWidth: CGFloat { isWide ? 22 : 34 }
    private var timeColumnWidth: CGFloat { isWide ? 40 : 62 }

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
    private func accessibilityLabel(_ row: ImsakiyeRow, isToday: Bool, isExpanded: Bool) -> String {
        let dayPart = copy.dayLine(row.day) ?? PanelText.string("Gün \(row.day)", arguments: [.integer(row.day)])
        var parts = [
            dayPart,
            Self.format(row.civilDate, timeZone: timeZone, pattern: "d MMMM EEEE"),
            "\(Prayer.imsak.displayName) \(clock(row.times[.imsak]))",
        ]
        if isWide || isExpanded {
            for prayer in [Prayer.gunes, .ogle, .ikindi] {
                parts.append("\(prayer.displayName) \(clock(row.times[prayer]))")
            }
        }
        parts.append("\(copy.targetLabel(.iftar)) \(clock(row.times[.aksam]))")
        if isWide || isExpanded {
            parts.append("\(Prayer.yatsi.displayName) \(clock(row.times[.yatsi]))")
        }
        if let special = row.specialDay, let line = copy.specialDayLine(special) {
            parts.append(line)
        }
        if isToday {
            parts.append(PanelText.string("bugün"))
        }
        return parts.joined(separator: ", ")
    }

    /// RM-FR-014: düz metin tablo.
    private func shareText(rows: [ImsakiyeRow]) -> String {
        let place = [model.settings.method.shortName, model.settings.location?.name].compactMap { $0 }.joined(separator: " · ")
        var lines = [PanelText.string("İmsakiye · \(place)", arguments: [.text("\(place)")])]
        lines.append(([PanelText.string("Gün"), PanelText.string("Tarih")] + Prayer.allCases.map(\.displayName)).joined(separator: "\t"))
        for row in rows {
            let times = Prayer.allCases.map { clock(row.times[$0]) }
            lines.append(([String(row.day), shortDate(row.civilDate)] + times).joined(separator: "\t"))
        }
        if period.isEstimated {
            lines.append(PanelText.string("Tarihler tahminidir"))
        }
        return lines.joined(separator: "\n")
    }
}
