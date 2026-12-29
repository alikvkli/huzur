import SwiftUI
import UIKit
import VakitKit

struct HatimView: View {
    let model: AppModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selection: UUID?
    @State private var starting = false
    @State private var editing: Edit?
    @State private var reading: JuzReading?
    /// "Hatmi bitir" dokunuşu bu ekrandayken geri alınabilir.
    @State private var justFinished: UUID?
    /// Yer değiştiren düğmelere düşen ikinci dokunuşu yutar. Bitirince ekran öteki hatme geçtiği için burada durur.
    @State private var lastChange = Date.distantPast

    private struct Edit: Identifiable {
        let item: Hatim
        var choosesNewEnd = false
        var id: UUID { item.id }
    }

    private var atmosphere: Atmosphere {
        .forPrayer(model.currentPrayer?.prayer, colorScheme: scheme)
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let today = DayKey(date: AppClock.adjust(context.date), timeZone: model.activeTimeZone)
            // Mukabele hep başta; seçim ve sıra başlatma gününe göre değişmez.
            let active = model.hatim.active.filter { !$0.isRamadan || model.isRamadanFeatureAvailable }
                .sorted { $0.isRamadan && !$1.isRamadan }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if size.isAccessibilitySize {
                            Text(PanelText.string("Hatim")).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                        }
                        if let justFinished { finishedNote(justFinished) }
                        if let item = active.first(where: { $0.id == selection }) ?? active.first {
                            if active.count > 1 {
                                switcher(active, current: item)
                            }
                            if let name = item.name { Text(name).font(.headline) }
                            HatimProgress(
                                model: model, item: item, today: today, atmosphere: atmosphere,
                                lastChange: $lastChange,
                                chooseEnd: { editing = Edit(item: item, choosesNewEnd: true) },
                                finish: { finish(item, on: today) },
                                isReading: reading != nil,
                                openReader: { reading = $0 },
                                reveal: { id in withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(id, anchor: .center) } }
                            )
                            .id(item.id)
                            VStack(spacing: 0) {
                                Button { editing = Edit(item: item) } label: { row(PanelText.string("Hatmi düzenle")) }
                                otherHatim(item, count: active.count, today: today)
                                history
                            }
                        } else {
                            Text(PanelText.string("Okuduğunuz cüzleri burada takip edebilirsiniz."))
                                .foregroundStyle(atmosphere.inkSecondary)
                            Button {
                                guard lastChange.allowsNextTap else { return }
                                starting = true
                            } label: {
                                Text(PanelText.string("Hatim başlat")).hatimAction(atmosphere)
                            }
                            .accessibilityIdentifier("hatim.start")
                            if !model.hatim.finished.isEmpty { history }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .id("hatim.top")
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: model.hatim)
                }
                .onChange(of: justFinished) { _, id in
                    if id != nil { proxy.scrollTo("hatim.top", anchor: .top) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.hatim)
        .onDisappear { justFinished = nil }
        .foregroundStyle(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .navigationTitle(size.isAccessibilitySize ? "" : PanelText.string("Hatim"))
        .navigationBarTitleDisplayMode(size.isAccessibilitySize ? .inline : .large)
        .toolbar(.visible, for: .navigationBar)
        .toolbarColorScheme(scheme, for: .navigationBar)
        .closesOnExternalOpen {
            starting = false
            editing = nil
            reading = nil
        }
        .juzReader($reading, edition: model.quranEdition, atmosphere: atmosphere)
        .sheet(isPresented: $starting) {
            NavigationStack { HatimStartView(model: model) { selection = $0; justFinished = nil } }
                .replaySuspended()
        }
        .sheet(item: $editing) { edit in
            NavigationStack { HatimEditView(model: model, item: edit.item, choosesNewEnd: edit.choosesNewEnd) }
                .replaySuspended()
        }
        .replaySuspended()
    }

    private func switcher(_ active: [Hatim], current: Hatim) -> some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                             : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            ForEach(active) { item in
                let selected = item.id == current.id
                Button { selection = item.id } label: {
                    Text(item.isRamadan ? PanelText.string("Mukabele") : PanelText.string("Hatmim"))
                        .font(.subheadline.weight(selected ? .bold : .medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: size.isAccessibilitySize ? .leading : .center)
                        .foregroundStyle(selected ? atmosphere.onAccent : atmosphere.ink)
                        .background(selected ? atmosphere.accent : .clear, in: Capsule())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier(item.isRamadan ? "hatim.ramadan" : "hatim.personal")
            }
        }
        .padding(3)
        .background(atmosphere.ink.opacity(0.09), in: RoundedRectangle(cornerRadius: 25))
    }

    /// Öteki türü başlatma yolu; mukabele penceresi kapalıysa yalnızca açılacağı gün yazar.
    @ViewBuilder
    private func otherHatim(_ item: Hatim, count: Int, today: DayKey) -> some View {
        let calendar = model.ramadanMode.calendar
        if count == 1, item.isRamadan || (model.isRamadanFeatureAvailable && model.hatim.canStartRamadan(today: today, calendar: calendar)) {
            Button { starting = true } label: { row(PanelText.string("Hatim başlat")) }
                .accessibilityIdentifier("hatim.start")
        } else if count == 1, model.isRamadanFeatureAvailable {
            VStack(alignment: .leading, spacing: 0) {
                Divider()
                VStack(alignment: .leading, spacing: 2) {
                    Text(PanelText.string("Ramazan mukabelesi"))
                    Text(model.hatim.ramadanStartAvailableOn(today: today, calendar: calendar)
                        .hatimAvailability(model.activeTimeZone))
                        .font(.footnote)
                }
                .foregroundStyle(atmosphere.inkSecondary)
                .padding(.vertical, 8)
                .frame(minHeight: 52)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("hatim.ramadanAvailability")
        }
    }

    private func finish(_ item: Hatim, on today: DayKey) {
        model.updateHatim { $0.finish(id: item.id, on: today) }
        lastChange = .now
        justFinished = item.id
        hatimAnnounce(PanelText.string("Hatim geçmişe eklendi."))
    }

    private func finishedNote(_ id: UUID) -> some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
        return layout {
            Label(PanelText.string("Hatim geçmişe eklendi."), systemImage: "checkmark.circle")
                .font(.headline)
            if !size.isAccessibilitySize { Spacer() }
            Button {
                guard lastChange.allowsNextTap else { return }
                lastChange = .now
                model.updateHatim { $0.undoFinish(id: id) }
                selection = id
                justFinished = nil
            } label: { Text(PanelText.string("Geri al")).fontWeight(.medium).frame(minWidth: 44, minHeight: 44) }
            .foregroundStyle(atmosphere.accent)
            .accessibilityIdentifier("hatim.undoFinish")
        }
    }

    private var history: some View {
        NavigationLink { HatimHistoryView(model: model) } label: { row(PanelText.string("Biten hatimler")) }
            .accessibilityIdentifier("hatim.history")
    }

    private func row(_ title: String) -> some View {
        VStack(spacing: 0) {
            Divider()
            HStack {
                Text(title).multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(atmosphere.inkSecondary)
            }
            .padding(.vertical, 10)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
    }
}

@MainActor
func hatimAnnounce(_ text: String) {
    guard UIAccessibility.isVoiceOverRunning else { return }
    AccessibilityNotification.Announcement(text).post()
}

extension View {
    func hatimAction(_ atmosphere: Atmosphere) -> some View {
        font(.headline)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(atmosphere.onAccent)
            .background(atmosphere.accent, in: Capsule())
    }
}

extension View {
    func juzReader(_ reading: Binding<JuzReading?>, edition: QuranBundle.Edition?, atmosphere: Atmosphere) -> some View {
        fullScreenCover(item: reading) { item in
            if let edition { JuzReaderView(edition: edition, reading: item, atmosphere: atmosphere) }
        }
        // Bayrak kapanır ya da onay geri alınırsa ekran kapanır.
        .onChange(of: edition == nil) { _, gone in
            if gone { reading.wrappedValue = nil }
        }
    }
}

private extension Date {
    var allowsNextTap: Bool { Date.now.timeIntervalSince(self) > 0.5 }
}

private struct HatimProgress: View {
    let model: AppModel
    let item: Hatim
    let today: DayKey
    let atmosphere: Atmosphere
    @Binding var lastChange: Date
    let chooseEnd: () -> Void
    let finish: () -> Void
    let isReading: Bool
    let openReader: (JuzReading) -> Void
    let reveal: (String) -> Void
    @State private var bulk = false
    @State private var added: Set<Int> = []
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let calendar = model.ramadanMode.calendar
        let status = HatimPlan.status(for: item, today: today, calendar: calendar)
        let next = HatimPlan.primaryJuz(for: item, today: today, calendar: calendar)
        let count = item.completed.count
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        VStack(alignment: .leading, spacing: 12) {
            layout {
                goal(status).frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    JuzRing(juz: (1...Hatim.juzCount).map { HatimGroup.Juz(n: $0, read: item.completed.contains($0)) },
                            next: next, size: 116, lineWidth: 8, atmosphere: atmosphere) { EmptyView() }
                        .accessibilityHidden(true)
                    Text(PanelText.string("\(count) / 30", arguments: [.integer(count)]))
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .accessibilityIdentifier("hatim.count")
                }
            }
            .padding(.bottom, 4)
            if case .ramadan(let year) = item.term, !status.isExpired, calendar.period(hijriYear: year).isEstimated {
                Text(PanelText.string("Tarihler tahminidir")).font(.footnote).foregroundStyle(atmosphere.inkSecondary)
            }
            if item.isComplete {
                Button { guarded(finish) } label: { Text(PanelText.string("Hatmi bitir")).hatimAction(atmosphere) }
                .accessibilityIdentifier("hatim.primary")
            } else if let next {
                let markRead = {
                    guarded {
                        change { $0.markRead(next) }
                        announceRead(next)
                    }
                }
                Group {
                    if let edition = model.quranEdition {
                        ReadingCard(edition: edition, juz: next, atmosphere: atmosphere, showsJuz: true, isReading: isReading,
                                    readIdentifier: "hatim.primary") {
                            openReader(JuzReading(juz: next, completed: item.completed) {
                                change { $0.markRead(next) }
                                announceRead(next)
                            })
                        } markRead: { markRead() }
                    } else {
                        Button(action: markRead) {
                            Text(PanelText.string("\(next). cüzü okudum", arguments: [.integer(next)])).hatimAction(atmosphere)
                        }
                        .opacity(bulk ? 0.5 : 1)
                        .accessibilityIdentifier("hatim.primary")
                    }
                }
                .disabled(bulk)
            } else if item.isRamadan, let done = status.finishedTodayJuz {
                // Düğmenin yeri korunur; ızgara parmağın altına kaymaz.
                Label(PanelText.string("\(done). cüz okundu", arguments: [.integer(done)]), systemImage: "checkmark")
                    .font(.headline)
                    .foregroundStyle(atmosphere.accent)
                    .padding(12)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background { Capsule().strokeBorder(atmosphere.separator, lineWidth: 1.5) }
            }
            if status.isExpired, !item.isRamadan {
                let actions = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                       : AnyLayout(HStackLayout(spacing: 24))
                actions {
                    textButton(PanelText.string("Yeni tarih seç"), action: chooseEnd)
                        .accessibilityIdentifier("hatim.newEnd")
                    textButton(PanelText.string("Süresiz yap")) { change { $0.setEnd(nil, today: today) } }
                        .accessibilityIdentifier("hatim.makeOpen")
                }
            }
            VStack(spacing: 0) {
                layout {
                    Text(bulk ? PanelText.string("Hangi cüze kadar okudunuz?") : PanelText.string("Okunan cüzler"))
                        .font(bulk ? .headline : .subheadline.weight(.medium))
                        .foregroundStyle(bulk ? atmosphere.accent : atmosphere.ink)
                    if !size.isAccessibilitySize { Spacer() }
                    if added.isEmpty, !item.isComplete { bulkButton }
                }
                // Düğme gidince satır daralmaz; ızgara parmağın altından kaymaz.
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .padding(.horizontal, 6)
                .id("hatim.gridTitle")
                JuzGrid(
                    completed: item.completed, highlighted: highlights(status, next), atmosphere: atmosphere,
                    highlightLabel: item.isRamadan ? PanelText.string("bugünün cüzü") : PanelText.string("sıradaki"),
                    hint: bulk ? PanelText.string("Bu cüze kadar hepsini işaretler") : ""
                ) { n in
                    guarded {
                        if bulk {
                            change { added = $0.markThrough(n) }
                            let marked = added.count
                            hatimAnnounce(PanelText.string("\(marked) cüz işaretlendi", arguments: [.integer(marked)]))
                        } else {
                            change { $0.toggle(n) }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(atmosphere.panel, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            if !added.isEmpty {
                layout {
                    let n = added.count
                    Text(PanelText.string("\(n) cüz işaretlendi", arguments: [.integer(n)]))
                    if !size.isAccessibilitySize { Spacer() }
                    Button {
                        let marks = added
                        change { $0.unmark(marks) }
                        hatimAnnounce(countText)
                    } label: { Text(PanelText.string("Geri al")).fontWeight(.medium).frame(minWidth: 44, minHeight: 44) }
                    .foregroundStyle(atmosphere.accent)
                    .accessibilityIdentifier("hatim.undo")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .id("hatim.undoRow")
            }
        }
        .onChange(of: added) { _, marks in
            guard size.isAccessibilitySize, !marks.isEmpty else { return }
            // "Geri al" satırı ancak bu güncellemeden sonra yerleşir.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(100))
                reveal("hatim.undoRow")
            }
        }
    }

    private var bulkButton: some View {
        Button {
            bulk.toggle()
            guard bulk else { return }
            hatimAnnounce(PanelText.string("Hangi cüze kadar okudunuz?"))
            if size.isAccessibilitySize { reveal("hatim.gridTitle") }
        } label: {
            Text(bulk ? PanelText.string("Vazgeç") : PanelText.string("Toplu işaretle")).frame(minHeight: 44)
        }
        .foregroundStyle(atmosphere.accent)
        .accessibilityIdentifier("hatim.bulk")
    }

    private var countText: String {
        let count = model.hatim.active.first { $0.id == item.id }?.completed.count ?? item.completed.count
        return PanelText.string("\(count) / 30", arguments: [.integer(count)])
    }

    private func announceRead(_ juz: Int) {
        hatimAnnounce(PanelText.string("\(juz). cüz okundu", arguments: [.integer(juz)]) + ", " + countText)
    }

    private func guarded(_ action: () -> Void) {
        guard lastChange.allowsNextTap else { return }
        action()
    }

    private func textButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.body.weight(.medium)).frame(minWidth: 44, minHeight: 44, alignment: .leading)
        }
        .foregroundStyle(atmosphere.accent)
    }

    private func change(_ edit: (inout Hatim) -> Void) {
        bulk = false
        added = []
        lastChange = .now
        model.updateHatim { $0.update(id: item.id, edit) }
    }

    private func highlights(_ status: HatimStatus, _ next: Int?) -> Set<Int> {
        if case .active(let day) = status, item.isRamadan { return Set(day.todayJuz) }
        return Set([next].compactMap { $0 })
    }

    @ViewBuilder private func goal(_ status: HatimStatus) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            switch status {
            case .complete, .expired, .open, .notStarted:
                Text(status.headline(for: item, zone: model.activeTimeZone))
            case .active(let day):
                let n = day.dayNumber
                let end = day.endsOn.hatimDate(model.activeTimeZone)
                Text(item.isRamadan
                     ? PanelText.string("Ramazan'ın \(n). günü", arguments: [.integer(n)])
                     : PanelText.string("\(n). gün · \(end) günü bitiyor", arguments: [.integer(n), .text(end)]))
                    .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                Text(status.headline(for: item, zone: model.activeTimeZone))
                if day.carriedOver > 0 {
                    Text(PanelText.string("Önceki günlerden \(day.carriedOver) cüz kaldı", arguments: [.integer(day.carriedOver)]))
                        .font(.subheadline).foregroundStyle(atmosphere.inkSecondary)
                }
            }
        }
        .font(.title.bold())
    }
}

extension HatimStatus {
    var isExpired: Bool {
        if case .expired = self { return true }
        return false
    }

    /// Bugünün cüzleri okunduysa sonuncusu.
    var finishedTodayJuz: Int? {
        if case .active(let day) = self, day.todayRemaining == 0 { return day.todayJuz.last }
        return nil
    }

    /// Hatim ekranının ve İbadet sekmesinin ortak durum cümlesi.
    func headline(for item: Hatim, zone: TimeZone) -> String {
        switch self {
        case .complete:
            return PanelText.string("Hatim tamamlandı")
        case .expired(let n):
            return PanelText.string("Süre doldu, \(n) cüz kaldı", arguments: [.integer(n)])
        case .open(let n):
            return PanelText.string("Sıradaki: \(n). cüz", arguments: [.integer(n)])
        case .notStarted(let start):
            let date = start.hatimDate(zone)
            return PanelText.string("Başlangıç: \(date)", arguments: [.text(date)])
        case .active(let day):
            let unread = day.todayJuz.filter { !item.completed.contains($0) }
            if day.todayRemaining == 0 {
                return PanelText.string("Bugünün hedefi tamam")
            } else if let first = unread.first, let last = unread.last, first != last {
                return PanelText.string("Bugün \(first). ve \(last). cüz", arguments: [.integer(first), .integer(last)])
            } else if let first = unread.first {
                return PanelText.string("Bugün \(first). cüz", arguments: [.integer(first)])
            }
            return PanelText.string("Bugün \(day.todayRemaining) cüz", arguments: [.integer(day.todayRemaining)])
        }
    }
}
