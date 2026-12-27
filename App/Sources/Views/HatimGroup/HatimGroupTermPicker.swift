import SwiftUI
import VakitKit

/// Süre seçimi: seçilince bitiş günü hemen yazar. Kurma, yeni tur ve süre değiştirme paylaşır.
struct HatimGroupTermPicker: View {
    enum Choice: Hashable, CaseIterable { case ramadan, week, month, custom, open }

    let model: AppModel
    let today: DayKey
    let atmosphere: Atmosphere
    @Binding var choice: Choice
    @Binding var customEnd: DayKey?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(PanelText.string("Süre")).font(.subheadline).foregroundStyle(atmosphere.inkSecondary).accessibilityAddTraits(.isHeader)
            HatimFlowLayout(spacing: 8) {
                ForEach(Self.available(model: model, today: today), id: \.self) { value in
                    let isSelected = value == choice
                    Button { choice = value } label: {
                        Text(title(value))
                            .fontWeight(isSelected ? .semibold : .medium)
                            .foregroundStyle(isSelected ? atmosphere.onAccent : atmosphere.ink)
                            .padding(.horizontal, 17)
                            .padding(.vertical, 8)
                            .frame(minHeight: 44)
                            .background {
                                if isSelected { Capsule().fill(atmosphere.accent) } else { Capsule().strokeBorder(atmosphere.separator, lineWidth: 1) }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("hatimGroup.term.\(value)")
                }
            }
            if choice == .custom {
                HatimDatePicker(today: today, zone: model.activeTimeZone, end: max(today, customEnd ?? Hatim.monthlyEnd(from: today))) { customEnd = $0 }
            }
            Text(detail).font(.subheadline).foregroundStyle(atmosphere.inkSecondary).accessibilityIdentifier("hatimGroup.termDetail")
        }
    }

    /// Ramazan, mukabele ile aynı günlerde açılır (HG-FR-002).
    static func available(model: AppModel, today: DayKey) -> [Choice] {
        let calendar = model.ramadanMode.calendar
        let opens = model.hatim.ramadanStartAvailableOn(today: today, calendar: calendar)
        return Choice.allCases.filter { $0 != .ramadan || (model.isRamadanFeatureAvailable && today >= opens) }
    }

    static func term(_ choice: Choice, customEnd: DayKey?, today: DayKey, model: AppModel) -> HatimGroupTerm {
        switch choice {
        case .ramadan: .ramadan(hijriYear: model.ramadanMode.calendar.currentOrNextPeriod(at: CivilDate(today)).hijriYear)
        case .week: .until(Hatim.weeklyEnd(from: today))
        case .month: .until(Hatim.monthlyEnd(from: today))
        case .custom: .until(max(today, customEnd ?? Hatim.monthlyEnd(from: today)))
        case .open: .open
        }
    }

    private func title(_ value: Choice) -> String {
        switch value {
        case .ramadan: PanelText.string("Ramazan")
        case .week: PanelText.string("Haftalık")
        case .month: PanelText.string("Aylık")
        case .custom: PanelText.string("Tarih seç")
        case .open: PanelText.string("Süresiz")
        }
    }

    private var detail: String {
        let end: DayKey
        switch Self.term(choice, customEnd: customEnd, today: today, model: model) {
        case .open: return PanelText.string("Bitiş günü olmaz.")
        case .until(let day): end = day
        case .ramadan(let year): end = DayKey(model.ramadanMode.calendar.period(hijriYear: year).end)
        }
        let date = end.hatimDate(model.activeTimeZone), days = today.days(to: end) + 1
        return PanelText.string("Son gün \(date), \(days) gün", arguments: [.text(date), .integer(days)])
    }
}

/// Sığmayan öğeyi alt satıra indirir.
struct HatimFlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, arrange(subviews, width: bounds.width).frames) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = [], x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            var size = view.sizeThatFits(.unspecified)
            if size.width > width { size = view.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if x > 0, x + size.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            row = max(row, size.height)
            widest = max(widest, x - spacing)
        }
        return (frames, CGSize(width: widest, height: y + row))
    }
}
