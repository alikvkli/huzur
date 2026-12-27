import SwiftUI
import VakitKit

extension DayKey {
    func hatimDate(_ zone: TimeZone, template: String = "dMMMMEEEE") -> String {
        let formatter = DateFormatter()
        formatter.timeZone = zone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: CivilDate(self).noon(in: zone))
    }

    /// "9 Ocak'ta başlatılabilir"
    func hatimAvailability(_ zone: TimeZone) -> String {
        let date = hatimDate(zone, template: "dMMMM")
        switch month {
        case 1, 2, 3, 5, 8, 12: return PanelText.string("\(date)'ta başlatılabilir", arguments: [.text(date)])
        case 4, 6, 7, 11: return PanelText.string("\(date)'da başlatılabilir", arguments: [.text(date)])
        default: return PanelText.string("\(date)'de başlatılabilir", arguments: [.text(date)])
        }
    }
}

/// Pasif seçenekte sistemin ek soldurmasını uygulamaz; başlatma günü okunur kalır.
private struct HatimOptionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct HatimStartView: View {
    let model: AppModel
    let didStart: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var choice: Choice?
    @State private var name = ""
    @State private var end: DayKey?
    @State private var includePrior = false

    private enum Choice { case ramadan, week, month, custom, open }
    private var personalAvailable: Bool { !model.hatim.active.contains { !$0.isRamadan } }
    private var selected: Choice { personalAvailable ? choice ?? .month : .ramadan }
    private var atmosphere: Atmosphere { .forPrayer(model.currentPrayer?.prayer, colorScheme: scheme) }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let today = DayKey(date: AppClock.adjust(context.date), timeZone: model.activeTimeZone)
            let calendar = model.ramadanMode.calendar
            let period = calendar.currentOrNextPeriod(at: CivilDate(today))
            let available = model.hatim.canStartRamadan(today: today, calendar: calendar)
            let prior = HatimPlan.expected(day: DayKey(period.start).days(to: today), of: period.dayCount)
            let custom = max(today, end ?? Hatim.monthlyEnd(from: today))
            let canStart = selected != .ramadan || (available && model.isRamadanFeatureAvailable)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(PanelText.string("Süre")).font(.headline).foregroundStyle(atmosphere.ink).accessibilityAddTraits(.isHeader).padding(.bottom, 12)
                    if model.isRamadanFeatureAvailable && !model.hatim.active.contains(where: \.isRamadan) {
                        let first = model.hatim.ramadanStartAvailableOn(today: today, calendar: calendar)
                        option(.ramadan, PanelText.string("Ramazan mukabelesi"),
                               (available ? preview(DayKey(period.start), DayKey(period.end)) : first.hatimAvailability(model.activeTimeZone))
                                + (period.isEstimated ? "\n" + PanelText.string("Tarihler tahminidir") : ""),
                               isEnabled: available)
                        if selected == .ramadan && prior > 0 {
                            let dayNumber = DayKey(period.start).days(to: today) + 1
                            Text(PanelText.string("Ramazan'ın \(dayNumber). günü", arguments: [.integer(dayNumber)]) + ". "
                                + PanelText.string("Önceki cüzleri okuduysanız işaretleyin."))
                                .font(.footnote).foregroundStyle(atmosphere.inkSecondary)
                                .padding(.leading, 36)
                            Toggle(PanelText.string("İlk \(prior) cüzü okundu say", arguments: [.integer(prior)]), isOn: $includePrior)
                                .padding(.vertical, 10)
                                .padding(.leading, 36)
                        }
                    }
                    if personalAvailable {
                        option(.week, PanelText.string("Haftalık"), preview(today, Hatim.weeklyEnd(from: today)))
                        option(.month, PanelText.string("Aylık"), preview(today, Hatim.monthlyEnd(from: today)))
                        option(.custom, PanelText.string("Tarih seç"),
                               selected == .custom ? preview(today, custom) : PanelText.string("En fazla 1 yıl sonrası"))
                        if selected == .custom {
                            HatimDatePicker(today: today, zone: model.activeTimeZone, end: custom) { end = $0 }
                        }
                        option(.open, PanelText.string("Süresiz"), PanelText.string("Günlük hedef olmaz"))
                    }
                    Divider()
                    HatimNameField(name: $name).padding(.top, 16)
                    Divider()
                    Button {
                        guard canStart else { return }
                        let term: HatimTerm = switch selected {
                        case .ramadan: .ramadan(hijriYear: period.hijriYear)
                        case .week: .until(Hatim.weeklyEnd(from: today))
                        case .month: .until(Hatim.monthlyEnd(from: today))
                        case .custom: .until(custom)
                        case .open: .open
                        }
                        var item = Hatim(name: name, startedOn: today, term: term)
                        if selected == .ramadan, includePrior { item.markThrough(prior) }
                        model.updateHatim { $0.start(item) }
                        didStart(item.id)
                        dismiss()
                    } label: { Text(PanelText.string("Başlat")).hatimAction(atmosphere) }
                    .disabled(!canStart)
                    .opacity(canStart ? 1 : 0.5)
                    .accessibilityIdentifier("hatim.confirm")
                    .padding(.top, 24)
                }
                .padding(20)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(PanelText.string("Hatim başlat"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(PanelText.string("İptal")) { dismiss() } } }
        .foregroundStyle(atmosphere.ink)
        .tint(atmosphere.accent)
        .atmosphereBackground(atmosphere)
        .toolbarColorScheme(scheme, for: .navigationBar)
        .replaySuspended()
    }

    private func option(_ value: Choice, _ title: String, _ detail: String, isEnabled: Bool = true) -> some View {
        let isSelected = isEnabled && selected == value
        return
        VStack(spacing: 0) {
            Divider()
            Button { choice = value } label: {
                HStack(spacing: 12) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title2).foregroundStyle(isSelected ? atmosphere.accent : atmosphere.inkSecondary)
                        .opacity(isEnabled ? 1 : 0.4)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).opacity(isEnabled ? 1 : 0.6)
                        Text(detail).font(.footnote).foregroundStyle(atmosphere.inkSecondary)
                    }
                    .multilineTextAlignment(.leading)
                }
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(HatimOptionStyle())
            .disabled(!isEnabled)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("hatim.option.\(value)")
        }
    }

    private func preview(_ start: DayKey, _ end: DayKey) -> String {
        let date = end.hatimDate(model.activeTimeZone)
        let days = start.days(to: end) + 1
        let low = HatimPlan.expected(day: 1, of: days)
        let high = Hatim.juzCount - HatimPlan.expected(day: days - 1, of: days)
        // 29 günlük Ramazan gibi: yalnızca son gün fazladan cüz düşer.
        if low != high, HatimPlan.expected(day: days - 1, of: days) == low * (days - 1) {
            return PanelText.string("\(date) biter · günde \(low) cüz, son gün \(high)",
                                    arguments: [.text(date), .integer(low), .integer(high)])
        }
        let range = low == high ? String(low) : "\(low)–\(high)"
        return PanelText.string("\(date) biter · günde \(range) cüz", arguments: [.text(date), .text(range)])
    }
}

struct HatimNameField: View {
    @Binding var name: String

    var body: some View {
        TextField(PanelText.string("Ad (isteğe bağlı)"), text: $name)
            .frame(minHeight: 48)
            .onChange(of: name) { _, value in name = String(value.prefix(40)) }
    }
}

struct HatimDatePicker: View {
    let today: DayKey
    let zone: TimeZone
    let end: DayKey
    let set: (DayKey) -> Void

    var body: some View {
        let first = CivilDate(today).startOfDay(in: zone)
        let last = CivilDate(today.adding(days: 365)).noon(in: zone)
        DatePicker(PanelText.string("Bitiş tarihi"), selection: Binding(
            get: { CivilDate(end).noon(in: zone) },
            set: { set(DayKey(date: $0, timeZone: zone)) }
        ), in: first...last, displayedComponents: .date)
        .environment(\.timeZone, zone)
        .frame(minHeight: 48)
    }
}
