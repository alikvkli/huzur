import VakitKit
import SwiftUI

/// Namaz, oruç, hatim ve zikirmatiği tek ekranda toplayan sekme (spec 021).
struct WorshipView: View {
    let model: AppModel
    @Binding var path: [WorshipRoute]

    @Environment(\.colorScheme) private var systemColorScheme

    private var hasLocation: Bool {
        model.settings.location != nil && model.todayTimes != nil && model.nextPrayer != nil
    }

    private var atmosphere: Atmosphere {
        guard hasLocation else { return .onboarding }
        return .forPrayer(model.currentPrayer?.prayer, colorScheme: systemColorScheme)
    }

    /// Vakitler ile aynı kural: gece vakitlerinde ekran açık temada da koyudur.
    private var effectiveColorScheme: ColorScheme {
        guard hasLocation, systemColorScheme == .light else { return .dark }
        switch model.currentPrayer?.prayer ?? .yatsi {
        case .imsak, .aksam, .yatsi: return .dark
        case .gunes, .ogle, .ikindi: return .light
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            WorshipRootView(model: model, atmosphere: atmosphere) { path = [.group($0)] }
                .toolbarColorScheme(effectiveColorScheme, for: .navigationBar, .tabBar)
                .navigationDestination(for: WorshipRoute.self) { route in
                    destination(route)
                        .toolbarColorScheme(effectiveColorScheme, for: .tabBar)
                }
        }
        .environment(\.colorScheme, effectiveColorScheme)
    }

    @ViewBuilder
    private func destination(_ route: WorshipRoute) -> some View {
        switch route {
        case .prayer: PrayerTrackingView(model: model)
        case .fasting: FastingView(model: model)
        case .hatim: HatimView(model: model)
        case .dhikr: DhikrCounterView(model: model)
        case .group(let id): HatimGroupView(model: model, groupID: id)
        }
    }
}

private struct WorshipRootView: View {
    private struct ReadJuz: Equatable {
        let juz: Int
        let hatim: UUID
    }

    let model: AppModel
    let atmosphere: Atmosphere
    let openGroup: (String) -> Void

    @Environment(FeatureTour.self) private var tour: FeatureTour?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Bölümün son eylemi geri alınabilir; ekrandan ayrılınca kalkar (IB-FR-016).
    @State private var lastFast: FastingActions.Completion?
    @State private var lastJuz: ReadJuz?
    /// Eylem düğmesi yerinde "Geri al"a döner; hızlı ikinci dokunuş işlemi geri almasın.
    @State private var lastChange = Date.distantPast
    @State private var isEnteringDebt = false
    @State private var isStartingHatim = false
    @State private var isAddingDhikr = false
    @State private var addsGroup: WorshipGroupAdding?

    private var isLarge: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = AppClock.adjust(context.date)
            let today = CivilDate(now, timeZone: model.activeTimeZone)
            let ramadanDay = model.isRamadanFeatureAvailable
                ? model.ramadanMode.calendar.period(containing: today)?.dayNumber(of: today)
                : nil
            let sections = model.worshipSections

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        header(dateLine(today: today, ramadanDay: ramadanDay))
                        ForEach(rows(sections, isRamadan: ramadanDay != nil), id: \.self) { row in
                            HStack(spacing: 10) {
                                ForEach(row, id: \.self) { route in
                                    section(route, isTile: row.count > 1, now: now, today: today, ramadanDay: ramadanDay)
                                        .tourTarget(tourStep(route, in: sections))
                                        .id(route)
                                }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 24)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: lastFast)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: model.hatim)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: model.fasting)
                }
                .onChange(of: tour?.current, initial: true) { _, step in
                    if step == .dhikr { proxy.scrollTo(WorshipRoute.dhikr, anchor: .bottom) }
                }
            }
        }
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        // Başlık içerikle aynı hizada durur; açılan ekranlar kendi çubuğunu gösterir.
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.selection, trigger: model.tracking.log)
        .sensoryFeedback(.selection, trigger: model.fasting)
        .sensoryFeedback(.selection, trigger: model.hatim)
        .closesOnExternalOpen {
            isEnteringDebt = false
            isStartingHatim = false
            isAddingDhikr = false
            addsGroup = nil
        }
        .sheet(item: $addsGroup) { item in
            NavigationStack {
                switch item {
                case .create: HatimGroupCreateView(model: model, didCreate: openGroup)
                case .join: HatimGroupJoinView(model: model, didJoin: openGroup)
                }
            }
            .replaySuspended()
        }
        .sheet(isPresented: $isAddingDhikr) {
            NavigationStack { DhikrEditView(model: model, atmosphere: atmosphere) }
                .replaySuspended()
        }
        .sheet(isPresented: $isEnteringDebt) {
            FastingDebtEditor(remaining: model.fasting.ledger.remaining, atmosphere: atmosphere) { count in
                model.updateFasting { $0.ledger.set(to: count) }
                lastFast = nil
            }
            .replaySuspended()
        }
        .sheet(isPresented: $isStartingHatim) {
            NavigationStack { HatimStartView(model: model) { _ in } }
                .replaySuspended()
        }
        .task(id: lastJuz) {
            // Günün hedefi sürüyorsa sıradaki cüze dönülür. VoiceOver kullanıcısı yetişsin diye orada süre işletilmez.
            guard let lastJuz, !UIAccessibility.isVoiceOverRunning else { return }
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled, let item = model.hatim.active.first(where: { $0.id == lastJuz.hatim }), !item.isComplete else { return }
            let today = DayKey(date: AppClock.now, timeZone: model.activeTimeZone)
            if !HatimPlan.status(for: item, today: today, calendar: model.ramadanMode.calendar).isGoalMet { self.lastJuz = nil }
        }
        .onDisappear {
            lastFast = nil
            lastJuz = nil
        }
        // Oruç ve hatim burada da işaretlenir; dokunma konumu işareti ele verir (IB-NFR-001).
        .replaySuspended()
    }

    private func header(_ date: String) -> some View {
        let title = Text(PanelText.string("İbadet"))
            .font(.largeTitle.bold())
            .foregroundStyle(atmosphere.ink)
            .accessibilityAddTraits(.isHeader)
        let day = Text(verbatim: date)
            .font(.subheadline)
            .foregroundStyle(atmosphere.inkSecondary)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                title
                Spacer(minLength: 0)
                day
            }
            .lineLimit(1)
            VStack(alignment: .leading, spacing: 0) {
                title
                day
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.top, 12)
    }

    /// Ramazan'da oruç öne geçer. Kalan küçük bölümler yan yana durur; tek kalırsa ya da yazı büyükse genişler (IB-FR-004).
    private func rows(_ sections: [WorshipRoute], isRamadan: Bool) -> [[WorshipRoute]] {
        let wide: [WorshipRoute] = isRamadan ? [.fasting, .prayer, .hatim] : [.prayer, .hatim]
        let small = sections.filter { !wide.contains($0) }
        let fits = dynamicTypeSize <= .xLarge
        return wide.filter(sections.contains).map { [$0] } + (fits && small.count > 1 ? [small] : small.map { [$0] })
    }

    private func dateLine(today: CivilDate, ramadanDay: Int?) -> String {
        let date = DayKey(today).hatimDate(model.activeTimeZone)
        guard let ramadanDay else { return date }
        return "\(date), " + PanelText.string("Ramazan'ın \(ramadanDay). günü", arguments: [.integer(ramadanDay)])
    }

    private func tourStep(_ route: WorshipRoute, in sections: [WorshipRoute]) -> FeatureTour.Step? {
        if route == .dhikr { return .dhikr }
        return route == sections.first ? .worship : nil
    }

    private func guarded(_ action: () -> Void) {
        guard Date.now.timeIntervalSince(lastChange) > 0.5 else { return }
        lastChange = .now
        action()
    }

    // MARK: - Bölümler

    @ViewBuilder
    private func section(_ route: WorshipRoute, isTile: Bool, now: Date, today: CivilDate, ramadanDay: Int?) -> some View {
        switch route {
        case .prayer: prayerSection(now: now, today: DayKey(today))
        case .fasting: fastingSection(isTile: isTile, now: now, today: today, isRamadan: ramadanDay != nil)
        case .hatim: hatimSection(today: DayKey(today), isRamadan: ramadanDay != nil)
        case .dhikr: dhikrSection(isTile: isTile)
        case .group: EmptyView()
        }
    }

    private func prayerSection(now: Date, today: DayKey) -> some View {
        let qada = model.tracking.qada.total
        let schedule = model.settings.safeSchedule()
        let marks = ObligatoryPrayer.allCases.map { prayer in
            WorshipPrayerArc.Mark(
                prayer: prayer,
                isMarked: model.tracking.log.isPerformed(prayer, on: today),
                canMark: schedule.map { PrayerLog.canMark(prayer, on: today, now: now, schedule: $0) } ?? false
            )
        }
        let current = marks.lastIndex(where: \.canMark)
        return WorshipSection(
            route: .prayer,
            title: PanelText.string("Namaz"),
            detail: qada > 0 ? PanelText.string("\(qada) kaza", arguments: [.integer(qada)]) : nil,
            atmosphere: atmosphere
        ) {
            VStack(alignment: .leading, spacing: 10) {
                WorshipPrayerArc(marks: marks, current: current, isCurrentOpen: model.currentPrayer?.prayer != .gunes, atmosphere: atmosphere) { model.toggleTrackedPrayer($0, on: today) }
                    // Dairelerin dış kenarı metin hizasına otursun.
                    .padding(.horizontal, isLarge ? 0 : -10)
                // Büyük yazıda beş satırın her biri zaten geniş bir düğmedir; dünün yatsısı satırlarda yoktur.
                if let schedule, let focus = focusedPrayer(marks, today: today, now: now, schedule: schedule), !isLarge || focus.day != today {
                    currentPrayer(focus)
                }
            }
        }
    }

    private struct FocusedPrayer {
        let prayer: ObligatoryPrayer
        let day: DayKey
        let isMarked: Bool
        let canMark: Bool
        let caption: String
    }

    /// Büyük düğmenin işaretlediği namaz. Gece yarısından imsaka kadar yatsı vakti sürer; dünün yatsısı gösterilir (IB-FR-010).
    private func focusedPrayer(_ marks: [WorshipPrayerArc.Mark], today: DayKey, now: Date, schedule: PrayerSchedule) -> FocusedPrayer? {
        func clock(_ date: Date) -> String { PrayerTimeFormat.clockString(for: date, timeZone: model.activeTimeZone) }
        if let mark = marks.last(where: \.canMark) {
            let times = schedule.day(now)
            let start = clock(times[mark.prayer.timeKey])
            let caption: String
            if mark.prayer == .sabah, now >= times[.gunes] {
                let end = clock(times[.gunes])
                caption = PanelText.string("Vakit \(start)–\(end)", arguments: [.text(start), .text(end)])
            } else {
                caption = PanelText.string("Vakit girişi \(start)", arguments: [.text(start)])
            }
            return FocusedPrayer(prayer: mark.prayer, day: today, isMarked: mark.isMarked, canMark: true, caption: caption)
        }
        let yesterday = today.adding(days: -1)
        let start = schedule.day(CivilDate(yesterday).noon(in: model.activeTimeZone))[.yatsi]
        let time = clock(start)
        return FocusedPrayer(
            prayer: .yatsi, day: yesterday, isMarked: model.tracking.log.isPerformed(.yatsi, on: yesterday), canMark: start <= now,
            caption: PanelText.string("Dün, vakit girişi \(time)", arguments: [.text(time)])
        )
    }

    private func currentPrayer(_ mark: FocusedPrayer) -> some View {
        let name = mark.prayer.trackingName
        let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            VStack(alignment: .leading, spacing: 0) {
                Text(PanelText.string("\(name) namazı", arguments: [.text(name)]))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(atmosphere.ink)
                Text(mark.isMarked ? PanelText.string("Kılındı") : mark.caption)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(atmosphere.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .replayMasked()
            .accessibilityElement(children: .combine)
            if mark.canMark {
                WorshipPillButton(
                    title: mark.isMarked ? PanelText.string("Geri al") : PanelText.string("Kıldım"),
                    label: mark.isMarked
                        ? PanelText.string("\(name) işaretini geri al", arguments: [.text(name)])
                        : PanelText.string("\(name) namazını kıldım", arguments: [.text(name)]),
                    identifier: mark.isMarked ? "worship.prayer.undo" : "worship.prayer.perform",
                    atmosphere: atmosphere,
                    style: mark.isMarked ? .plain : .solid
                ) {
                    guarded { model.toggleTrackedPrayer(mark.prayer, on: mark.day) }
                }
            }
        }
        .frame(minHeight: 48)
    }

    private func fastingSection(isTile: Bool, now: Date, today: CivilDate, isRamadan: Bool) -> some View {
        let ledger = model.fasting.ledger
        let debt = PanelText.string("\(ledger.remaining) gün kaza", arguments: [.integer(ledger.remaining)])
        return WorshipSection(
            route: .fasting,
            title: PanelText.string("Oruç"),
            detail: isRamadan && ledger.remaining > 0 ? debt : nil,
            atmosphere: atmosphere
        ) {
            if isRamadan {
                VStack(alignment: .leading, spacing: 8) {
                    Text(PanelText.string("Bugün oruç tuttunuz mu?"))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(atmosphere.ink)
                    FastingTodayView(model: model, today: today, now: now, atmosphere: atmosphere)
                }
            } else if let completion = lastFast {
                fastingRow(debt, isTile: isTile, count: ledger.remaining, button: PanelText.string("Geri al"), buttonLabel: PanelText.string("Kaza orucunu geri al"), identifier: "worship.fasting.undo", style: .plain) {
                    guarded {
                        FastingActions(model: model).undo([completion])
                        lastFast = nil
                    }
                }
            } else if ledger.remaining > 0 {
                fastingRow(debt, isTile: isTile, count: ledger.remaining, button: PanelText.string("1 gün tuttum"), buttonLabel: PanelText.string("1 kaza orucu tuttum"), identifier: "worship.fasting.perform") {
                    guarded { lastFast = FastingActions(model: model).performOne() }
                }
            } else if ledger.performedByYear.values.contains(where: { $0 > 0 }) {
                if isTile {
                    WorshipTile(text: PanelText.string("Kaza orucu borcunuz yok."), atmosphere: atmosphere) { EmptyView() }
                } else {
                    WorshipRow(title: PanelText.string("Kaza orucu borcunuz yok."), atmosphere: atmosphere)
                }
            } else {
                fastingRow(
                    PanelText.string("Kaza orucunuzu ekleyin"),
                    isTile: isTile,
                    button: PanelText.string("Ekle"),
                    buttonLabel: PanelText.string("Kaza orucu ekle"),
                    identifier: "worship.fasting.add"
                ) { isEnteringDebt = true }
            }
        }
    }

    @ViewBuilder
    private func fastingRow(
        _ title: String, isTile: Bool, count: Int? = nil, button: String, buttonLabel: String, identifier: String,
        style: WorshipPill.Style = .soft, perform: @escaping () -> Void
    ) -> some View {
        if isTile {
            WorshipTile(text: title, number: count.map(String.init), atmosphere: atmosphere) {
                WorshipPillButton(title: button, label: buttonLabel, identifier: identifier, atmosphere: atmosphere, style: style, fills: true, action: perform)
            }
        } else {
            WorshipRow(title: title, button: button, buttonLabel: buttonLabel, identifier: identifier, atmosphere: atmosphere, style: style, perform: perform)
        }
    }

    private func hatimSection(today: DayKey, isRamadan: Bool) -> some View {
        let item = model.featuredHatim(isRamadan: isRamadan)
        let hasGroups = model.isHatimGroupAvailable
        let isUnused = item == nil && model.hatimGroups.groups.isEmpty
        let add = PanelText.string("Grup ekle"), together = PanelText.string("Grupla oku")
        return WorshipSection(
            route: .hatim,
            title: item?.isRamadan == true ? PanelText.string("Mukabele") : PanelText.string("Hatim"),
            atmosphere: atmosphere,
            hasAccessory: hasGroups && !isUnused,
            accessory: {
                if hasGroups, !isUnused {
                    WorshipGroupMenu(adding: $addsGroup, title: add) {
                        Text(add)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(atmosphere.accent)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 0) {
                if let item {
                    ringLayout {
                        hatimRing(item, today: today)
                        hatimRow(item, today: today)
                    }
                } else if isUnused, hasGroups {
                    ringLayout {
                        hatimRing(nil, today: today)
                        VStack(alignment: .leading, spacing: 10) {
                            Text(PanelText.string("Kendi hızınızda ya da birlikte bir hatim okuyun."))
                                .font(.subheadline)
                                .foregroundStyle(atmosphere.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 8) { startActions(together) }
                                VStack(alignment: .leading, spacing: 8) { startActions(together) }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    WorshipRow(title: PanelText.string("Kendi hızınızda bir hatim okuyun"), atmosphere: atmosphere) { startButton }
                }
                if hasGroups { WorshipGroupRows(model: model, today: today, atmosphere: atmosphere) }
            }
        }
    }

    private var ringLayout: AnyLayout {
        isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
    }

    private var startButton: some View {
        WorshipPillButton(title: PanelText.string("Başlat"), label: PanelText.string("Hatim başlat"),
                          identifier: "worship.hatim.start", atmosphere: atmosphere) { isStartingHatim = true }
    }

    @ViewBuilder
    private func startActions(_ together: String) -> some View {
        startButton
        WorshipGroupMenu(adding: $addsGroup, title: together) { WorshipPill(title: together, atmosphere: atmosphere) }
    }

    private func hatimRing(_ item: Hatim?, today: DayKey) -> some View {
        let next = item.flatMap { HatimPlan.primaryJuz(for: $0, today: today, calendar: model.ramadanMode.calendar) }
        let juz = (1...Hatim.juzCount).map { HatimGroup.Juz(n: $0, read: item?.completed.contains($0) ?? false) }
        return JuzRing(juz: juz, next: next, size: 76, lineWidth: 6, atmosphere: atmosphere) {
            if let item {
                VStack(spacing: -2) {
                    Text(verbatim: "\(item.completed.count)").font(.system(size: 22, weight: .semibold)).foregroundStyle(atmosphere.ink)
                    Text(verbatim: "/ \(Hatim.juzCount)").font(.system(size: 12)).foregroundStyle(atmosphere.inkSecondary)
                }
                .monospacedDigit()
            }
        }
        .accessibilityHidden(item == nil)
    }

    @ViewBuilder
    private func hatimRow(_ item: Hatim, today: DayKey) -> some View {
        let calendar = model.ramadanMode.calendar
        let status = HatimPlan.status(for: item, today: today, calendar: calendar)
        let headline = status.headline(for: item, zone: model.activeTimeZone)
        let carriedOver = item.isRamadan ? status.carriedOverText : nil
        if let juz = lastJuz?.juz, lastJuz?.hatim == item.id, item.completed.contains(juz) {
            WorshipRow(
                title: PanelText.string("\(juz). cüz okundu", arguments: [.integer(juz)]),
                button: PanelText.string("Geri al"),
                buttonLabel: PanelText.string("\(juz). cüzü geri al", arguments: [.integer(juz)]),
                identifier: "worship.hatim.undo",
                atmosphere: atmosphere,
                style: .plain
            ) {
                guarded {
                    model.updateHatim { $0.update(id: item.id) { $0.unmark([juz]) } }
                    lastJuz = nil
                    let count = item.completed.count - 1
                    hatimAnnounce(PanelText.string("\(count) / 30", arguments: [.integer(count)]))
                }
            }
        } else if item.isComplete {
            WorshipRow(title: headline, atmosphere: atmosphere) {
                NavigationLink(value: WorshipRoute.hatim) {
                    WorshipPill(title: PanelText.string("Hatmi bitir"), atmosphere: atmosphere)
                }
                .buttonStyle(.plain)
            }
        } else if let juz = HatimPlan.primaryJuz(for: item, today: today, calendar: calendar), !status.isGoalMet {
            // Düğmenin hangi cüzü işaretleyeceği yazılı olmalı; hedef alt satırdadır.
            let next = PanelText.string("Sıradaki: \(juz). cüz", arguments: [.integer(juz)])
            WorshipRow(
                title: PanelText.string("\(juz). cüz", arguments: [.integer(juz)]),
                caption: carriedOver ?? (headline == next ? PanelText.string("Sıradaki") : headline),
                button: PanelText.string("Okudum"),
                buttonLabel: PanelText.string("\(juz). cüzü okudum", arguments: [.integer(juz)]),
                identifier: "worship.hatim.read",
                atmosphere: atmosphere
            ) {
                guarded {
                    model.updateHatim { $0.update(id: item.id) { $0.markRead(juz) } }
                    lastJuz = ReadJuz(juz: juz, hatim: item.id)
                    hatimAnnounce(PanelText.string("\(juz). cüz okundu", arguments: [.integer(juz)]))
                }
            }
        } else {
            WorshipRow(title: headline, caption: carriedOver, atmosphere: atmosphere) { EmptyView() }
        }
    }

    private func dhikrSection(isTile: Bool) -> some View {
        WorshipSection(route: .dhikr, title: PanelText.string("Zikirmatik"), atmosphere: atmosphere) {
            if let dhikr = model.dhikr.selected {
                if isTile {
                    WorshipTile(text: dhikrCount(dhikr), number: dhikr.count.formatted(), caption: dhikr.name, atmosphere: atmosphere) {
                        dhikrLink(dhikr, fills: true)
                    }
                } else {
                    WorshipRow(title: dhikr.name, caption: dhikrCount(dhikr), atmosphere: atmosphere) { dhikrLink(dhikr, fills: false) }
                }
            } else {
                let title = PanelText.string("Yeni zikir ekle")
                let button = WorshipPillButton(title: PanelText.string("Ekle"), label: title, identifier: "worship.dhikr.add",
                                               atmosphere: atmosphere, fills: isTile) { isAddingDhikr = true }
                if isTile {
                    WorshipTile(text: title, atmosphere: atmosphere) { button }
                } else {
                    WorshipRow(title: title, atmosphere: atmosphere) { button }
                }
            }
        }
    }

    private func dhikrLink(_ dhikr: Dhikr, fills: Bool) -> some View {
        let title = dhikr.count == 0 ? PanelText.string("Başla") : PanelText.string("Devam et")
        return NavigationLink(value: WorshipRoute.dhikr) { WorshipPill(title: title, atmosphere: atmosphere, fills: fills) }
            .buttonStyle(.plain)
            .accessibilityLabel(PanelText.string("Zikirmatiği aç"))
            .accessibilityInputLabels([title, PanelText.string("Zikirmatiği aç")])
            .accessibilityIdentifier("worship.dhikr.open")
    }

    private func dhikrCount(_ dhikr: Dhikr) -> String {
        guard let target = dhikr.target, target > 0 else { return dhikr.count.formatted() }
        return "\(dhikr.count.formatted()) / \(target.formatted())"
    }
}

private extension HatimStatus {
    var carriedOverText: String? {
        guard case .active(let day) = self, day.carriedOver > 0 else { return nil }
        return PanelText.string("Önceki günlerden \(day.carriedOver) cüz kaldı", arguments: [.integer(day.carriedOver)])
    }

    var isGoalMet: Bool {
        if case .active(let day) = self { return day.todayRemaining == 0 }
        return false
    }
}
