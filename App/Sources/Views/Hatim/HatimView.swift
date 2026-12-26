import SwiftUI
import VakitKit

struct HatimView: View {
    let model: AppModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var size
    @State private var selection: UUID?
    @State private var starting = false
    @State private var editing: Hatim?

    private var atmosphere: Atmosphere {
        .forPrayer(model.currentPrayer?.prayer, colorScheme: scheme)
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let today = DayKey(date: AppClock.adjust(context.date), timeZone: model.activeTimeZone)
            let active = model.hatim.active.filter { !$0.isRamadan || model.isRamadanFeatureAvailable }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if size.isAccessibilitySize {
                        Text(PanelText.string("Hatim")).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    }
                    if let item = active.first(where: { $0.id == selection }) ?? active.first {
                        if active.count > 1 {
                            switcher(active, current: item)
                        }
                        if let name = item.name { Text(name).font(.headline) }
                        HatimProgress(model: model, item: item, today: today, atmosphere: atmosphere)
                            .id(item.id)
                        VStack(spacing: 0) {
                            Button { editing = item } label: { row(PanelText.string("Hatmi düzenle")) }
                            if active.count == 1 && model.isRamadanFeatureAvailable {
                                Button { starting = true } label: { row(PanelText.string("Hatim başlat")) }
                                    .accessibilityIdentifier("hatim.start")
                            }
                            history
                        }
                    } else {
                        Text(PanelText.string("Okuduğunuz cüzleri burada takip edebilirsiniz."))
                            .foregroundStyle(atmosphere.inkSecondary)
                        Button { starting = true } label: {
                            Text(PanelText.string("Hatim başlat")).hatimAction(atmosphere)
                        }
                        .accessibilityIdentifier("hatim.start")
                        if !model.hatim.finished.isEmpty { history }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
        }
        .foregroundStyle(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .navigationTitle(size.isAccessibilitySize ? "" : PanelText.string("Hatim"))
        .navigationBarTitleDisplayMode(size.isAccessibilitySize ? .inline : .large)
        .toolbar(.visible, for: .navigationBar)
        .toolbarColorScheme(scheme, for: .navigationBar)
        .sheet(isPresented: $starting) {
            NavigationStack { HatimStartView(model: model) { selection = $0 } }
                .replaySuspended()
        }
        .sheet(item: $editing) { item in
            NavigationStack { HatimEditView(model: model, item: item) }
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
                        .background(selected ? Color(uiColor: .systemBackground) : .clear, in: Capsule())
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

extension View {
    func hatimAction(_ atmosphere: Atmosphere) -> some View {
        font(.headline)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(atmosphere.onAccent)
            .background(atmosphere.accent, in: Capsule())
    }
}

private struct HatimProgress: View {
    let model: AppModel
    let item: Hatim
    let today: DayKey
    let atmosphere: Atmosphere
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
            goal(status)
            if case .ramadan(let year) = item.term, calendar.period(hijriYear: year).isEstimated {
                Text(PanelText.string("Tarihler tahminidir")).font(.footnote).foregroundStyle(atmosphere.inkSecondary)
            }
            if item.isComplete {
                Button {
                    model.updateHatim { $0.finish(id: item.id, on: today) }
                } label: { Text(PanelText.string("Hatmi bitir")).hatimAction(atmosphere) }
                .accessibilityIdentifier("hatim.primary")
            } else if let next {
                Button { change { $0.markRead(next) } } label: {
                    Text(PanelText.string("\(next). cüzü okudum", arguments: [.integer(next)])).hatimAction(atmosphere)
                }
                .disabled(bulk)
                .opacity(bulk ? 0.5 : 1)
                .accessibilityIdentifier("hatim.primary")
            }
            layout {
                Text(bulk ? PanelText.string("Hangi cüze kadar okudunuz?") : PanelText.string("Okunan cüzler"))
                    .font(.subheadline.weight(.medium))
                if !size.isAccessibilitySize { Spacer() }
                Text(PanelText.string("\(count) / 30", arguments: [.integer(count)]))
                    .monospacedDigit().accessibilityIdentifier("hatim.count")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
            JuzGrid(completed: item.completed, highlighted: highlights(status, next), atmosphere: atmosphere) { n in
                if bulk {
                    change { added = $0.markThrough(n) }
                } else {
                    change { $0.toggle(n) }
                }
            }
            if !added.isEmpty {
                layout {
                    let n = added.count
                    Text(PanelText.string("\(n) cüz işaretlendi", arguments: [.integer(n)]))
                    Button {
                        let marks = added
                        change { $0.unmark(marks) }
                    } label: { Text(PanelText.string("Geri al")).frame(minHeight: 44) }
                    .foregroundStyle(atmosphere.accent)
                    .accessibilityIdentifier("hatim.undo")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if !item.isComplete {
                Button { bulk.toggle() } label: {
                    Text(bulk ? PanelText.string("Vazgeç") : PanelText.string("Toplu işaretle")).frame(minHeight: 44)
                }
                .foregroundStyle(atmosphere.accent)
                .accessibilityIdentifier("hatim.bulk")
            }
        }
    }

    private func change(_ edit: (inout Hatim) -> Void) {
        bulk = false
        added = []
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
