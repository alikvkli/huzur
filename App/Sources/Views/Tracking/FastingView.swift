import VakitKit
import SwiftUI

/// Kaza orucu borcu ve Ramazan günleri ekranı (spec 019).
struct FastingView: View {
    let model: AppModel

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var debtSize: CGFloat = 52

    @State private var isEditingDebt = false
    @State private var debtInput = ""
    @State private var lastCompletion: Completion?
    @State private var dialogDay: DayEntry?
    @State private var debtAlertDay: DayEntry?
    @State private var pendingAlertTask: Task<Void, Never>?

    private struct Completion {
        let id = UUID()
        let date: Date
        let timeZone: TimeZone
    }

    private struct DayEntry: Identifiable, Equatable {
        let ramadanDay: Int
        let civilDate: CivilDate
        let dayKey: DayKey

        var id: DayKey { dayKey }
    }

    private var atmosphere: Atmosphere {
        .forPrayer(model.currentPrayer?.prayer, colorScheme: colorScheme)
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = AppClock.adjust(context.date)
            let timeZone = model.activeTimeZone
            let todayCivil = CivilDate(now, timeZone: timeZone)
            let todayKey = DayKey(todayCivil)
            let calendar = model.ramadanMode.calendar
            let activeRamadan: (period: RamadanPeriod, dayNumber: Int)? = {
                guard model.isRamadanFeatureAvailable,
                      let period = calendar.period(containing: todayCivil),
                      let dayNumber = period.dayNumber(of: todayCivil)
                else { return nil }
                return (period, dayNumber)
            }()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if dynamicTypeSize.isAccessibilitySize {
                        Text(PanelText.string("Oruç takibi"))
                            .font(.largeTitle.bold())
                            .foregroundStyle(atmosphere.ink)
                            .accessibilityAddTraits(.isHeader)
                    }

                    if let activeRamadan {
                        activeRamadanContent(
                            period: activeRamadan.period,
                            todayRamadanDay: activeRamadan.dayNumber,
                            todayCivil: todayCivil,
                            todayKey: todayKey,
                            now: now,
                            timeZone: timeZone
                        )
                    } else {
                        outsideRamadanContent(
                            todayCivil: todayCivil,
                            now: now,
                            timeZone: timeZone,
                            calendar: calendar
                        )
                    }
                }
                .padding(24)
            }
        }
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .navigationTitle(dynamicTypeSize.isAccessibilitySize ? "" : PanelText.string("Oruç takibi"))
        .navigationBarTitleDisplayMode(dynamicTypeSize.isAccessibilitySize ? .inline : .large)
        .toolbar(.visible, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .confirmationDialog(
            dialogDay.map { Self.format($0.civilDate, timeZone: model.activeTimeZone, pattern: "d MMMM EEEE") } ?? "",
            isPresented: Binding(
                get: { dialogDay != nil },
                set: { if !$0 { dialogDay = nil } }
            ),
            titleVisibility: .visible,
            presenting: dialogDay
        ) { entry in
            Button(PanelText.string("Tuttum")) {
                _ = model.markFast(.fasted, on: entry.dayKey)
            }
            Button(PanelText.string("Tutmadım")) {
                let wasLinked = model.fasting.log.linkedDays.contains(entry.dayKey)
                if model.markFast(.missed, on: entry.dayKey), !wasLinked {
                    // Seçim menüsü kapanırken yeni uyarı düşmesin diye kapanışı bekle.
                    scheduleDebtAlert(for: entry)
                }
            }
            if model.fasting.log.marks[entry.dayKey] != nil {
                Button(PanelText.string("İşareti kaldır"), role: .destructive) {
                    model.clearFastMark(on: entry.dayKey)
                }
            }
            Button(PanelText.string("Vazgeç"), role: .cancel) {}
        } message: { entry in
            Text(PanelText.string("Ramazan'ın \(entry.ramadanDay). günü", arguments: [.integer(entry.ramadanDay)]))
        }
        .alert(
            PanelText.string("Kaza borcuna eklensin mi?"),
            isPresented: Binding(
                get: { debtAlertDay != nil },
                set: { if !$0 { debtAlertDay = nil } }
            ),
            presenting: debtAlertDay
        ) { entry in
            Button(PanelText.string("Borca ekle")) {
                model.addFastToDebt(entry.dayKey)
            }
            Button(PanelText.string("Şimdi değil"), role: .cancel) {}
        } message: { entry in
            let dayMonth = Self.format(entry.civilDate, timeZone: model.activeTimeZone, pattern: "d MMMM")
            Text(PanelText.string("\(dayMonth) için kalan sayı 1 artar.", arguments: [.text(dayMonth)]))
        }
        .sheet(isPresented: $isEditingDebt) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(PanelText.string("0 ile 9999 arasında bir sayı girin."))
                            .font(.footnote)
                            .foregroundStyle(atmosphere.inkSecondary)
                        TextField(PanelText.string("Kalan kaza orucu"), text: $debtInput)
                            .accessibilityLabel(PanelText.string("Kalan kaza orucu"))
                            .keyboardType(.numberPad)
                            .font(VakitFont.rowTime)
                            .foregroundStyle(atmosphere.ink)
                            .frame(minHeight: 44)
                        divider
                    }
                    .padding(24)
                }
                .atmosphereBackground(atmosphere)
                .tint(atmosphere.accent)
                .navigationTitle(PanelText.string("Kaza sayısını düzenle"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbarColorScheme(colorScheme, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(PanelText.string("İptal")) { isEditingDebt = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(PanelText.string("Kaydet")) {
                            guard let count = parsedDebtCount else { return }
                            model.updateFasting { $0.ledger.set(to: count) }
                            lastCompletion = nil
                            isEditingDebt = false
                        }
                        .disabled(parsedDebtCount == nil)
                    }
                }
            }
            .replaySuspended()
        }
        .task(id: lastCompletion?.id) {
            guard let id = lastCompletion?.id else { return }
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, lastCompletion?.id == id else { return }
            lastCompletion = nil
        }
        .onDisappear {
            pendingAlertTask?.cancel()
        }
        .replaySuspended()
    }

    // MARK: - Ramazan dışı

    @ViewBuilder
    private func outsideRamadanContent(
        todayCivil: CivilDate,
        now: Date,
        timeZone: TimeZone,
        calendar: RamadanCalendar
    ) -> some View {
        let debt = model.fasting.ledger.remaining
        let yearlyCount = model.fasting.ledger.performed(inYearOf: now, timeZone: timeZone)

        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(PanelText.string("Kalan kaza orucu"))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)

                rowLayout {
                    Text(debt, format: .number)
                        .font(VakitFont.heroClock(size: debtSize))
                        .foregroundStyle(atmosphere.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .accessibilityIdentifier("fasting.remaining")

                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer()
                    }

                    editDebtButton
                }

                Text(PanelText.string("Bu yıl \(yearlyCount) kaza orucu tuttunuz", arguments: [.integer(yearlyCount)]))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
            }

            Button {
                let actionNow = AppClock.now
                let tz = model.activeTimeZone
                var didPerform = false
                model.updateFasting {
                    didPerform = $0.ledger.performOne(now: actionNow, timeZone: tz)
                }
                if didPerform {
                    lastCompletion = Completion(date: actionNow, timeZone: tz)
                }
            } label: {
                Text(PanelText.string("1 kaza orucu tuttum"))
                    .font(VakitFont.rowName.weight(.semibold))
                    .foregroundStyle(atmosphere.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .padding(.horizontal, 16)
                    .background(atmosphere.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(debt == 0)
            .opacity(debt == 0 ? 0.35 : 1)
            .accessibilityIdentifier("fasting.performOne")

            if let completion = lastCompletion {
                rowLayout {
                    Text(PanelText.string("1 azaldı"))
                        .foregroundStyle(atmosphere.inkSecondary)

                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer()
                    }

                    Button {
                        model.updateFasting {
                            $0.ledger.undo(now: completion.date, timeZone: completion.timeZone)
                        }
                        lastCompletion = nil
                    } label: {
                        Text(PanelText.string("Geri al"))
                            .fontWeight(.medium)
                            .foregroundStyle(atmosphere.accent)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("fasting.undo")
                }
                .font(.footnote)
            }
        }

        if model.isRamadanFeatureAvailable {
            ramadanOverviewSection(todayCivil: todayCivil, timeZone: timeZone, calendar: calendar)
        }
    }

    @ViewBuilder
    private func ramadanOverviewSection(
        todayCivil: CivilDate,
        timeZone: TimeZone,
        calendar: RamadanCalendar
    ) -> some View {
        let nextPeriod = calendar.nextPeriod(after: todayCivil)
        let daysRemaining = todayCivil.days(to: nextPeriod.start)
        let startText = Self.format(nextPeriod.start, timeZone: timeZone, pattern: "d MMMM EEEE")

        VStack(alignment: .leading, spacing: 10) {
            Text(PanelText.string("Ramazan"))
                .font(.title3.weight(.semibold))
                .foregroundStyle(atmosphere.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8)

            VStack(spacing: 0) {
                divider
                infoRow(title: PanelText.string("Başlangıç"), value: startText)
                divider
                infoRow(
                    title: PanelText.string("Kalan"),
                    value: PanelText.string("\(daysRemaining) gün", arguments: [.integer(daysRemaining)])
                )
                divider
            }

            let latest = calendar.latestPeriod(onOrBefore: todayCivil)
            let hasFinishedMarks = latest.end < todayCivil && (1...latest.dayCount).contains {
                model.fasting.log.marks[DayKey(latest.date(ofDay: $0))] != nil
            }

            if hasFinishedMarks {
                VStack(alignment: .leading, spacing: 8) {
                    Text(PanelText.string("Geçen Ramazan"))
                        .font(.footnote)
                        .foregroundStyle(atmosphere.inkSecondary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 12)

                    ramadanDaysList(period: latest, upperDay: latest.dayCount, timeZone: timeZone)
                }
            } else {
                Text(PanelText.string("Ramazan'da tuttuğunuz günleri burada işaretleyebilirsiniz."))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
            }
        }
    }

    // MARK: - Ramazan'da

    @ViewBuilder
    private func activeRamadanContent(
        period: RamadanPeriod,
        todayRamadanDay: Int,
        todayCivil: CivilDate,
        todayKey: DayKey,
        now: Date,
        timeZone: TimeZone
    ) -> some View {
        let debt = model.fasting.ledger.remaining
        let todayMark = model.fasting.log.marks[todayKey]
        let isTodayLinked = model.fasting.log.linkedDays.contains(todayKey)
        let maghrib = model.settings.safeSchedule()?.day(now)[.aksam]
        let canMarkTodayFasted = FastingLog.canMark(
            .fasted,
            on: todayKey,
            now: now,
            maghrib: maghrib,
            timeZone: timeZone
        )
        let todayFormatted = Self.format(todayCivil, timeZone: timeZone, pattern: "d MMMM EEEE")

        VStack(alignment: .leading, spacing: 10) {
            Text(PanelText.string("Ramazan'ın \(todayRamadanDay). günü", arguments: [.integer(todayRamadanDay)]))
                .font(.title3.weight(.semibold))
                .foregroundStyle(atmosphere.ink)
                .accessibilityAddTraits(.isHeader)

            Text(PanelText.string("Bugün, \(todayFormatted)", arguments: [.text(todayFormatted)]))
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)

            let capsuleLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 10))
                : AnyLayout(HStackLayout(spacing: 10))

            capsuleLayout {
                todayCapsuleButton(
                    title: PanelText.string("Tuttum"),
                    isSelected: todayMark == .fasted,
                    isEnabled: canMarkTodayFasted,
                    identifier: "fasting.today.fasted"
                ) {
                    if todayMark == .fasted {
                        model.clearFastMark(on: todayKey)
                    } else {
                        _ = model.markFast(.fasted, on: todayKey)
                    }
                }

                todayCapsuleButton(
                    title: PanelText.string("Tutmadım"),
                    isSelected: todayMark == .missed,
                    isEnabled: true,
                    identifier: "fasting.today.missed"
                ) {
                    if todayMark == .missed {
                        model.clearFastMark(on: todayKey)
                    } else {
                        let wasLinked = model.fasting.log.linkedDays.contains(todayKey)
                        if model.markFast(.missed, on: todayKey), !wasLinked {
                            pendingAlertTask?.cancel()
                            debtAlertDay = DayEntry(
                                ramadanDay: todayRamadanDay,
                                civilDate: todayCivil,
                                dayKey: todayKey
                            )
                        }
                    }
                }
            }
            .padding(.top, 2)

            if !canMarkTodayFasted, let maghrib {
                let iftarClock = PrayerTimeFormat.clockString(for: maghrib, timeZone: timeZone)
                Text(PanelText.string("“Tuttum” iftar vaktinde açılır, \(iftarClock).", arguments: [.text(iftarClock)]))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
            }

            if todayMark == .missed {
                if isTodayLinked {
                    Text(PanelText.string("Kaza borcuna eklendi"))
                        .font(.footnote)
                        .foregroundStyle(atmosphere.inkSecondary)
                } else {
                    Button {
                        model.addFastToDebt(todayKey)
                    } label: {
                        Text(PanelText.string("Borca ekle"))
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(atmosphere.accent)
                            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("fasting.addToDebt")
                }
            }
        }

        VStack(spacing: 0) {
            divider
            rowLayout {
                Text(PanelText.string("Kalan kaza orucu"))
                    .font(VakitFont.rowName)
                    .foregroundStyle(atmosphere.ink)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer()
                }

                HStack(spacing: 16) {
                    Text(debt, format: .number)
                        .font(VakitFont.rowTime.weight(.semibold))
                        .foregroundStyle(atmosphere.ink)
                        .accessibilityIdentifier("fasting.remaining")

                    editDebtButton
                }
            }
            .frame(minHeight: 48)
            divider
        }

        if todayRamadanDay > 1 {
            VStack(alignment: .leading, spacing: 8) {
                Text(PanelText.string("Önceki günler"))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .accessibilityAddTraits(.isHeader)

                ramadanDaysList(period: period, upperDay: todayRamadanDay - 1, timeZone: timeZone)
            }
        }
    }

    // MARK: - Bileşenler

    private func todayCapsuleButton(
        title: String,
        isSelected: Bool,
        isEnabled: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(VakitFont.rowName.weight(isEnabled ? .semibold : .regular))
                .foregroundStyle(
                    isSelected
                        ? atmosphere.onAccent
                        : (isEnabled ? atmosphere.accent : atmosphere.inkSecondary)
                )
                .frame(maxWidth: .infinity, minHeight: 46)
                .padding(.horizontal, 12)
                .background {
                    if isSelected {
                        Capsule().fill(atmosphere.accent)
                    } else {
                        Capsule().strokeBorder(
                            isEnabled ? atmosphere.accent : atmosphere.separator,
                            lineWidth: 1.5
                        )
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

    private func ramadanDaysList(
        period: RamadanPeriod,
        upperDay: Int,
        timeZone: TimeZone
    ) -> some View {
        let days = Array(stride(from: upperDay, through: 1, by: -1))
        return VStack(spacing: 0) {
            ForEach(days, id: \.self) { dayNumber in
                divider
                ramadanDayRow(period: period, ramadanDay: dayNumber, timeZone: timeZone)
            }
            divider
        }
    }

    private func ramadanDayRow(
        period: RamadanPeriod,
        ramadanDay: Int,
        timeZone: TimeZone
    ) -> some View {
        let civil = period.date(ofDay: ramadanDay)
        let dayKey = DayKey(civil)
        let mark = model.fasting.log.marks[dayKey]
        let isLinked = model.fasting.log.linkedDays.contains(dayKey)
        let dayMonth = Self.format(civil, timeZone: timeZone, pattern: "d MMMM")
        let weekday = Self.format(civil, timeZone: timeZone, pattern: "EEEE")
        let fullDate = Self.format(civil, timeZone: timeZone, pattern: "d MMMM EEEE")
        let subtitle = (mark == .missed && isLinked)
            ? PanelText.string("\(weekday) · borca eklendi", arguments: [.text(weekday)])
            : weekday

        return VStack(alignment: .trailing, spacing: 0) {
            Button {
                dialogDay = DayEntry(ramadanDay: ramadanDay, civilDate: civil, dayKey: dayKey)
            } label: {
                rowLayout {
                    HStack(alignment: .center, spacing: 8) {
                        Text(ramadanDay, format: .number)
                            .font(VakitFont.rowTime)
                            .foregroundStyle(atmosphere.inkSecondary)
                            .frame(minWidth: 28, alignment: .leading)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(dayMonth)
                                .font(VakitFont.rowName)
                                .foregroundStyle(atmosphere.ink)
                            Text(subtitle)
                                .font(.footnote)
                                .foregroundStyle(atmosphere.inkSecondary)
                        }
                    }

                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer(minLength: 8)
                    }

                    dayMarkLabel(mark: mark)
                        .frame(minHeight: 44)
                }
                .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 6 : 0)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(dayAccessibilityLabel(
                ramadanDay: ramadanDay,
                fullDate: fullDate,
                mark: mark,
                isLinked: isLinked
            ))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("fasting.day.\(ramadanDay)")

            if mark == .missed, !isLinked {
                Button {
                    model.addFastToDebt(dayKey)
                } label: {
                    Text(PanelText.string("Borca ekle"))
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(atmosphere.accent)
                        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(fullDate)
                .accessibilityIdentifier("fasting.addToDebt")
            }
        }
    }

    @ViewBuilder
    private func dayMarkLabel(mark: FastMark?) -> some View {
        switch mark {
        case .fasted:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle")
                Text(PanelText.string("Tuttum"))
            }
            .font(VakitFont.rowName)
            .foregroundStyle(atmosphere.ink)
        case .missed:
            HStack(spacing: 6) {
                Image(systemName: "minus.circle")
                Text(PanelText.string("Tutmadım"))
            }
            .font(VakitFont.rowName)
            .foregroundStyle(atmosphere.ink)
        case nil:
            Text(PanelText.string("İşaretle"))
                .font(VakitFont.rowName.weight(.medium))
                .foregroundStyle(atmosphere.accent)
        }
    }

    private func dayAccessibilityLabel(
        ramadanDay: Int,
        fullDate: String,
        mark: FastMark?,
        isLinked: Bool
    ) -> String {
        let status: String = switch mark {
        case .fasted:
            PanelText.string("tuttum")
        case .missed:
            isLinked ? PanelText.string("tutmadım, borca eklendi") : PanelText.string("tutmadım")
        case nil:
            PanelText.string("işaretlenmedi")
        }
        return PanelText.string(
            "\(ramadanDay). gün, \(fullDate), \(status)",
            arguments: [.integer(ramadanDay), .text(fullDate), .text(status)]
        )
    }

    private var editDebtButton: some View {
        Button {
            debtInput = String(model.fasting.ledger.remaining)
            isEditingDebt = true
        } label: {
            Text(PanelText.string("Düzenle"))
                .font(VakitFont.rowName.weight(.medium))
                .foregroundStyle(atmosphere.accent)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("fasting.edit")
    }

    private func infoRow(title: String, value: String) -> some View {
        rowLayout {
            Text(title)
                .font(VakitFont.rowName)
                .foregroundStyle(atmosphere.ink)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 12)
            }
            Text(value)
                .font(VakitFont.rowTime)
                .foregroundStyle(atmosphere.ink)
        }
        .frame(minHeight: 48)
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 6 : 0)
        .accessibilityElement(children: .combine)
    }

    private func scheduleDebtAlert(for entry: DayEntry) {
        pendingAlertTask?.cancel()
        pendingAlertTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            debtAlertDay = entry
        }
    }

    private var parsedDebtCount: Int? {
        let trimmed = debtInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.compactMap(\.wholeNumberValue)
        guard !digits.isEmpty,
              digits.count == trimmed.count,
              digits.allSatisfy({ $0 < 10 }),
              let count = Int(digits.map(String.init).joined()),
              count <= FastingLedger.maxCount
        else { return nil }
        return count
    }

    private var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
    }

    private var divider: some View {
        Rectangle()
            .fill(atmosphere.separator)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }

    private static func format(_ day: CivilDate, timeZone: TimeZone, pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: day.noon(in: timeZone))
    }
}
