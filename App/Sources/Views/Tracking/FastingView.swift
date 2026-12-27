import VakitKit
import SwiftUI

/// Kaza orucu borcu ve Ramazan günleri ekranı (spec 019).
struct FastingView: View {
    let model: AppModel

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @ScaledMetric(relativeTo: .largeTitle) private var debtSize: CGFloat = 52

    @State private var isEditingDebt = false
    /// Geri alma süresi içindeki dokunuşlar; "Geri al" hepsini birden alır.
    @State private var completions: [FastingActions.Completion] = []
    @State private var dialogDay: DayEntry?
    @State private var debtAlertDay: DayKey?
    /// Borç sorusu sorulan gün; soru kapanana kadar satırdaki "Borca ekle" gizlenir.
    @State private var questionedDay: DayKey?
    @State private var pendingAlertTask: Task<Void, Never>?

    private struct DayEntry: Identifiable, Equatable {
        let ramadanDay: Int
        let civilDate: CivilDate
        let dayKey: DayKey

        var id: DayKey { dayKey }
    }

    private var actions: FastingActions { FastingActions(model: model) }

    private var atmosphere: Atmosphere {
        .forPrayer(model.currentPrayer?.prayer, colorScheme: colorScheme)
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = AppClock.adjust(context.date)
            let timeZone = model.activeTimeZone
            let todayCivil = CivilDate(now, timeZone: timeZone)
            let calendar = model.ramadanMode.calendar
            let activeRamadan: (period: RamadanPeriod, dayNumber: Int)? = {
                guard model.isRamadanFeatureAvailable,
                      let period = calendar.period(containing: todayCivil),
                      let dayNumber = period.dayNumber(of: todayCivil)
                else { return nil }
                return (period, dayNumber)
            }()

            ScrollViewReader { proxy in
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
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: model.fasting)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: completions.count)
                }
                .onChange(of: completions.count) { _, count in
                    // Büyük yazıda satır sekme çubuğunun altında belirebilir.
                    guard count > 0, dynamicTypeSize.isAccessibilitySize else { return }
                    withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(Self.undoRowID, anchor: .center) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.fasting)
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .navigationTitle(dynamicTypeSize.isAccessibilitySize ? "" : PanelText.string("Oruç takibi"))
        .navigationBarTitleDisplayMode(dynamicTypeSize.isAccessibilitySize ? .inline : .large)
        .toolbar(.visible, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .fastingDebtQuestion(
            for: debtAlertDay,
            isPresented: Binding(
                get: { debtAlertDay != nil },
                set: { if !$0 { debtAlertDay = nil; questionedDay = nil } }
            ),
            model: model
        )
        .closesOnExternalOpen { isEditingDebt = false }
        .sheet(isPresented: $isEditingDebt) {
            FastingDebtEditor(remaining: model.fasting.ledger.remaining, atmosphere: atmosphere) { count in
                model.updateFasting { $0.ledger.set(to: count) }
                completions = []
            }
            .replaySuspended()
        }
        .task(id: completions.last?.id) {
            guard !completions.isEmpty, !voiceOverEnabled else { return }
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled else { return }
            completions = []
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

            if debt > 0 {
                primaryButton(PanelText.string("1 kaza orucu tuttum"), identifier: "fasting.performOne", action: performOne)
            } else if yearlyCount > 0 {
                Text(PanelText.string("Kaza orucu borcunuz yok."))
                    .font(VakitFont.rowName)
                    .foregroundStyle(atmosphere.ink)
            } else {
                primaryButton(PanelText.string("Kaza sayısını gir"), identifier: "fasting.enterDebt") {
                    isEditingDebt = true
                }
                Text(PanelText.string("Kaza orucunuz varsa sayısını girin."))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
            }

            if !completions.isEmpty {
                rowLayout {
                    Text(PanelText.string("\(completions.count) azaldı", arguments: [.integer(completions.count)]))
                        .foregroundStyle(atmosphere.inkSecondary)

                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer()
                    }

                    Button(action: undoCompletions) {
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(Self.undoRowID)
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
        let startText = Self.format(nextPeriod.start, timeZone: timeZone, pattern: nextPeriod.start.year == todayCivil.year ? "d MMMM EEEE" : "d MMMM yyyy")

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

            if nextPeriod.isEstimated { estimatedNote }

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
        now: Date,
        timeZone: TimeZone
    ) -> some View {
        let debt = model.fasting.ledger.remaining
        let todayFormatted = Self.format(todayCivil, timeZone: timeZone, pattern: "d MMMM EEEE")

        VStack(alignment: .leading, spacing: 10) {
            Text(PanelText.string("Ramazan'ın \(todayRamadanDay). günü", arguments: [.integer(todayRamadanDay)]))
                .font(.title3.weight(.semibold))
                .foregroundStyle(atmosphere.ink)
                .accessibilityAddTraits(.isHeader)

            Text(PanelText.string("Bugün, \(todayFormatted)", arguments: [.text(todayFormatted)]))
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)

            if period.isEstimated { estimatedNote }

            FastingTodayView(model: model, today: todayCivil, now: now, atmosphere: atmosphere)
                .padding(.top, 2)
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
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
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

    // MARK: - Eylemler

    private func performOne() {
        guard let completion = actions.performOne(previous: completions.count) else { return }
        completions.append(completion)
    }

    private func undoCompletions() {
        actions.undo(completions)
        completions = []
    }

    // MARK: - Bileşenler

    private static let undoRowID = "fasting.undoRow"

    private var estimatedNote: some View {
        Text(PanelText.string("Tarihler tahminidir"))
            .font(.footnote)
            .foregroundStyle(atmosphere.inkSecondary)
    }

    @ViewBuilder
    private func dayActions(for entry: DayEntry) -> some View {
        Button(PanelText.string("Tuttum")) { actions.markFasted(on: entry.dayKey) }
        Button(PanelText.string("Tutmadım")) {
            if actions.markMissed(on: entry.dayKey) {
                // Seçim menüsü kapanırken yeni uyarı düşmesin diye kapanışı bekle.
                scheduleDebtAlert(for: entry)
            }
        }
        if model.fasting.log.marks[entry.dayKey] != nil {
            Button(PanelText.string("İşareti kaldır"), role: .destructive) { actions.clearMark(on: entry.dayKey) }
        }
        Button(PanelText.string("Vazgeç"), role: .cancel) {}
    }

    private func primaryButton(_ title: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(VakitFont.rowName.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(atmosphere.onAccent)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(atmosphere.accent, in: Capsule())
        }
        .buttonStyle(.plain)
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

        return VStack(alignment: .leading, spacing: 0) {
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
            .accessibilityLabel(dayAccessibilityLabel(
                ramadanDay: ramadanDay,
                fullDate: fullDate,
                mark: mark,
                isLinked: isLinked
            ))
            .accessibilityIdentifier("fasting.day.\(ramadanDay)")
            .confirmationDialog(
                fullDate,
                isPresented: Binding(
                    get: { dialogDay?.dayKey == dayKey },
                    set: { if !$0, dialogDay?.dayKey == dayKey { dialogDay = nil } }
                ),
                titleVisibility: .visible
            ) {
                dayActions(for: DayEntry(ramadanDay: ramadanDay, civilDate: civil, dayKey: dayKey))
            } message: {
                Text(PanelText.string("Ramazan'ın \(ramadanDay). günü", arguments: [.integer(ramadanDay)]))
            }

            if mark == .missed, !isLinked, questionedDay != dayKey {
                FastingTextButton(title: PanelText.string("Borca ekle"), atmosphere: atmosphere) {
                    actions.addToDebt(dayKey)
                }
                // Eylem, gün numarasının değil tarihin altında durur.
                .padding(.leading, dynamicTypeSize.isAccessibilitySize ? 0 : 36)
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
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 6 : 0)
        .accessibilityElement(children: .combine)
    }

    private func scheduleDebtAlert(for entry: DayEntry) {
        pendingAlertTask?.cancel()
        questionedDay = entry.dayKey
        pendingAlertTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            debtAlertDay = entry.dayKey
        }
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

    static func format(_ day: CivilDate, timeZone: TimeZone, pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from: day.noon(in: timeZone))
    }
}

/// Borç girişi; başlangıç değerini kendi durumunda tutar, böylece ilk açılışta da doğrudur.
struct FastingDebtEditor: View {
    let atmosphere: Atmosphere
    let onSave: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var input: String
    @FocusState private var isFocused: Bool

    init(remaining: Int, atmosphere: Atmosphere, onSave: @escaping (Int) -> Void) {
        self.atmosphere = atmosphere
        self.onSave = onSave
        _input = State(initialValue: remaining == 0 ? "" : String(remaining))
    }

    private var count: Int? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.compactMap(\.wholeNumberValue)
        guard !digits.isEmpty,
              digits.count == trimmed.count,
              digits.allSatisfy({ $0 < 10 }),
              let count = Int(digits.map(String.init).joined()),
              count <= FastingLedger.maxCount
        else { return nil }
        return count
    }

    private var isInvalid: Bool { !input.isEmpty && count == nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("0", text: $input)
                        .accessibilityLabel(PanelText.string("Kalan kaza orucu"))
                        .accessibilityIdentifier("fasting.debtField")
                        .keyboardType(.numberPad)
                        .focused($isFocused)
                        .font(VakitFont.rowTime)
                        .foregroundStyle(atmosphere.ink)
                        .frame(minHeight: 44)
                    Rectangle()
                        .fill(isInvalid ? atmosphere.ink : atmosphere.separator)
                        .frame(height: isInvalid ? 1.5 : 0.5)
                        .accessibilityHidden(true)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if isInvalid {
                            Image(systemName: "exclamationmark.circle.fill")
                                .accessibilityHidden(true)
                        }
                        Text(PanelText.string("0 ile 9999 arasında bir sayı girin."))
                    }
                    .font(.footnote.weight(isInvalid ? .semibold : .regular))
                    .foregroundStyle(isInvalid ? atmosphere.ink : atmosphere.inkSecondary)
                }
                .padding(24)
            }
            .atmosphereBackground(atmosphere)
            .tint(atmosphere.accent)
            .navigationTitle(PanelText.string("Kaza orucu sayısı"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PanelText.string("İptal")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(PanelText.string("Kaydet")) {
                        guard let count else { return }
                        onSave(count)
                        dismiss()
                    }
                    .disabled(count == nil)
                }
            }
        }
        .onAppear { isFocused = true }
        .onChange(of: isInvalid) { _, invalid in
            if invalid {
                AccessibilityNotification.Announcement(PanelText.string("0 ile 9999 arasında bir sayı girin.")).post()
            }
        }
    }
}
