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
                        let cards = cards(sections, isRamadan: ramadanDay != nil)
                        let tools = sections.filter { !cards.contains($0) }
                        header(dateLine(today: today, ramadanDay: ramadanDay))
                        ForEach(cards, id: \.self) { route in
                            // İkili kart hatmin üstünde, hatim yoksa en sondadır.
                            if route == .hatim, !tools.isEmpty { tiles(tools) }
                            section(route, now: now, today: today, ramadanDay: ramadanDay)
                                .tourTarget(route == .dhikr ? .dhikr : route == cards.first ? .worship : nil)
                                .id(route)
                        }
                        if !cards.contains(.hatim), !tools.isEmpty { tiles(tools) }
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
        VStack(alignment: .leading, spacing: 0) {
            Text(PanelText.string("İbadet"))
                .font(.largeTitle.bold())
                .foregroundStyle(atmosphere.ink)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: date)
                .font(.subheadline)
                .foregroundStyle(atmosphere.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    /// Oruç ve Zikirmatik yan yana durur; tek kalan ya da büyük yazıdaki kart tam genişliktedir (IB-FR-004).
    private func tiles(_ routes: [WorshipRoute]) -> some View {
        let layout = isLarge ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            // Sık kullanılan sayaç önce gelir.
            ForEach(routes.reversed(), id: \.self) { tile($0) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func tile(_ route: WorshipRoute) -> some View {
        if route == .dhikr {
            let dhikr = model.dhikr.selected
            WorshipTile(
                route: route, title: PanelText.string("Zikirmatik"), icon: Image("tesbih"),
                value: dhikr.map(dhikrCount),
                caption: dhikr?.name ?? PanelText.string("Yeni zikir ekle"),
                atmosphere: atmosphere
            )
            .tourTarget(.dhikr)
            .id(route)
        } else {
            let ledger = model.fasting.ledger
            let hasDebt = ledger.remaining > 0
            WorshipTile(
                route: route, title: PanelText.string("Oruç"), icon: Image(systemName: "moon"),
                value: hasDebt ? PanelText.string("\(ledger.remaining) gün kaza", arguments: [.integer(ledger.remaining)]) : nil,
                caption: hasDebt ? nil : ledger.performedByYear.values.contains(where: { $0 > 0 })
                    ? PanelText.string("Kaza orucu borcunuz yok.")
                    : PanelText.string("Kaza orucunuzu ekleyin"),
                atmosphere: atmosphere
            )
        }
    }

    /// Oruç ve Zikirmatik ikili karttadır; Ramazan'da oruç kart olarak öne geçer.
    /// Namaz ve hatim kapalıysa ikisi de tam bölümdür, ekran boş kalmaz (IB-FR-004).
    private func cards(_ sections: [WorshipRoute], isRamadan: Bool) -> [WorshipRoute] {
        let main: [WorshipRoute] = isRamadan ? [.fasting, .prayer, .hatim] : [.prayer, .hatim]
        let shown = main.filter(sections.contains)
        return shown.isEmpty ? sections : shown
    }

    private func dateLine(today: CivilDate, ramadanDay: Int?) -> String {
        let date = DayKey(today).hatimDate(model.activeTimeZone)
        guard let ramadanDay else { return date }
        return "\(date), " + PanelText.string("Ramazan'ın \(ramadanDay). günü", arguments: [.integer(ramadanDay)])
    }

    private func guarded(_ action: () -> Void) {
        guard Date.now.timeIntervalSince(lastChange) > 0.5 else { return }
        lastChange = .now
        action()
    }

    // MARK: - Bölümler

    @ViewBuilder
    private func section(_ route: WorshipRoute, now: Date, today: CivilDate, ramadanDay: Int?) -> some View {
        switch route {
        case .prayer: prayerSection(now: now, today: DayKey(today))
        case .fasting: fastingSection(now: now, today: today, isRamadan: ramadanDay != nil)
        case .hatim: hatimSection(today: DayKey(today), isRamadan: ramadanDay != nil)
        case .dhikr: dhikrSection
        case .group: EmptyView()
        }
    }

    private func prayerSection(now: Date, today: DayKey) -> some View {
        let qada = model.tracking.qada.total
        let schedule = model.settings.safeSchedule()
        let marks = ObligatoryPrayer.allCases.map { prayer in
            WorshipPrayerColumns.Mark(
                prayer: prayer,
                time: schedule.map { PrayerTimeFormat.clockString(for: $0.day(now)[prayer.timeKey], timeZone: model.activeTimeZone) } ?? "",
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
            VStack(alignment: .leading, spacing: 12) {
                WorshipPrayerColumns(marks: marks, current: current, isCurrentOpen: model.currentPrayer?.prayer != .gunes, atmosphere: atmosphere) { model.toggleTrackedPrayer($0, on: today) }
                    // Beş sütun kartın kenarına kadar yayılır.
                    .padding(.horizontal, isLarge ? 0 : -8)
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
        /// Yalnızca sütundaki saatin anlatmadığı durumda yazar: sabahın vakti çıktıysa ya da gün dünse.
        let caption: String?
    }

    /// Büyük düğmenin işaretlediği namaz. Gece yarısından imsaka kadar yatsı vakti sürer; dünün yatsısı gösterilir (IB-FR-010).
    private func focusedPrayer(_ marks: [WorshipPrayerColumns.Mark], today: DayKey, now: Date, schedule: PrayerSchedule) -> FocusedPrayer? {
        func clock(_ date: Date) -> String { PrayerTimeFormat.clockString(for: date, timeZone: model.activeTimeZone) }
        if let mark = marks.last(where: \.canMark) {
            let times = schedule.day(now)
            let start = clock(times[mark.prayer.timeKey])
            let caption: String?
            if mark.prayer == .sabah, now >= times[.gunes] {
                let end = clock(times[.gunes])
                caption = PanelText.string("Vakit \(start)–\(end)", arguments: [.text(start), .text(end)])
            } else {
                caption = nil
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

    @ViewBuilder
    private func currentPrayer(_ mark: FocusedPrayer) -> some View {
        let name = mark.prayer.trackingName
        if mark.isMarked {
            WorshipRow(
                title: PanelText.string("\(name) namazı", arguments: [.text(name)]),
                caption: PanelText.string("Kılındı"),
                button: PanelText.string("Geri al"),
                buttonLabel: PanelText.string("\(name) işaretini geri al", arguments: [.text(name)]),
                identifier: "worship.prayer.undo",
                atmosphere: atmosphere,
                style: .plain
            ) {
                guarded { model.toggleTrackedPrayer(mark.prayer, on: mark.day) }
            }
            .frame(minHeight: 50)
        } else {
            VStack(spacing: 8) {
                if let caption = mark.caption {
                    Text(caption)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(atmosphere.inkSecondary)
                        .replayMasked()
                }
                if mark.canMark {
                    let title = PanelText.string("\(name) namazını kıldım", arguments: [.text(name)])
                    Button {
                        guarded { model.toggleTrackedPrayer(mark.prayer, on: mark.day) }
                    } label: {
                        Text(title)
                            .font(.headline)
                            .foregroundStyle(atmosphere.onAccent)
                            .padding(12)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(atmosphere.accent, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityInputLabels([title, PanelText.string("Kıldım")])
                    .accessibilityIdentifier("worship.prayer.perform")
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func fastingSection(now: Date, today: CivilDate, isRamadan: Bool) -> some View {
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
                WorshipRow(title: debt, button: PanelText.string("Geri al"), buttonLabel: PanelText.string("Kaza orucunu geri al"), identifier: "worship.fasting.undo", atmosphere: atmosphere, style: .plain) {
                    guarded {
                        FastingActions(model: model).undo([completion])
                        lastFast = nil
                    }
                }
            } else if ledger.remaining > 0 {
                WorshipRow(title: debt, button: PanelText.string("1 gün tuttum"), buttonLabel: PanelText.string("1 kaza orucu tuttum"), identifier: "worship.fasting.perform", atmosphere: atmosphere) {
                    guarded { lastFast = FastingActions(model: model).performOne() }
                }
            } else if ledger.performedByYear.values.contains(where: { $0 > 0 }) {
                WorshipRow(title: PanelText.string("Kaza orucu borcunuz yok."), atmosphere: atmosphere)
            } else {
                WorshipRow(
                    title: PanelText.string("Kaza orucunuzu ekleyin"),
                    button: PanelText.string("Ekle"),
                    buttonLabel: PanelText.string("Kaza orucu ekle"),
                    identifier: "worship.fasting.add",
                    atmosphere: atmosphere
                ) { isEnteringDebt = true }
            }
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
                } else if !hasGroups {
                    WorshipRow(title: PanelText.string("Kendi hızınızda bir hatim okuyun"), atmosphere: atmosphere) { startButton }
                }
                if hasGroups { WorshipGroupRows(model: model, today: today, startsWithDivider: item != nil, atmosphere: atmosphere) }
                // Grup varken kişisel hatim önerisi geri planda, son satırdır.
                if hasGroups, item == nil, !isUnused { startRow(isRamadan: isRamadan) }
            }
        }
    }

    private var ringLayout: AnyLayout {
        isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
    }

    private func startRow(isRamadan: Bool) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(atmosphere.separator).frame(height: 0.5).accessibilityHidden(true)
                .padding(.top, 8)
            Button { isStartingHatim = true } label: {
                HStack(spacing: 14) {
                    Image(systemName: "plus").font(.title3).foregroundStyle(atmosphere.accent).frame(width: 40)
                        .accessibilityHidden(true)
                    // Ramazan'da aynı sayfadan mukabele de başlar.
                    Text(isRamadan ? PanelText.string("Hatim başlat") : PanelText.string("Kişisel hatim başlat"))
                        .font(VakitFont.rowName)
                        .foregroundStyle(atmosphere.ink)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("worship.hatim.start")
        }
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

    private var dhikrSection: some View {
        WorshipSection(route: .dhikr, title: PanelText.string("Zikirmatik"), atmosphere: atmosphere) {
            if let dhikr = model.dhikr.selected {
                WorshipRow(title: dhikr.name, caption: dhikrCount(dhikr), atmosphere: atmosphere) { dhikrLink(dhikr) }
            } else {
                let title = PanelText.string("Yeni zikir ekle")
                WorshipRow(title: title, button: PanelText.string("Ekle"), buttonLabel: title, identifier: "worship.dhikr.add", atmosphere: atmosphere) {
                    isAddingDhikr = true
                }
            }
        }
    }

    private func dhikrLink(_ dhikr: Dhikr) -> some View {
        let title = dhikr.count == 0 ? PanelText.string("Başla") : PanelText.string("Devam et")
        return NavigationLink(value: WorshipRoute.dhikr) { WorshipPill(title: title, atmosphere: atmosphere) }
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
