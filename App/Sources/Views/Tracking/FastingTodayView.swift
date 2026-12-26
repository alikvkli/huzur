import VakitKit
import SwiftUI

/// Oruç kaydını değiştirir ve borç değişimini VoiceOver'a duyurur. Oruç ekranı ile İbadet sekmesi paylaşır.
@MainActor
struct FastingActions {
    struct Completion: Identifiable, Equatable {
        let id = UUID()
        let date: Date
        let timeZone: TimeZone
    }

    let model: AppModel

    /// Borç 0 ise `nil`. `previous`, birlikte geri alınacak önceki dokunuş sayısıdır.
    func performOne(previous: Int = 0) -> Completion? {
        let completion = Completion(date: AppClock.now, timeZone: model.activeTimeZone)
        var didPerform = false
        model.updateFasting {
            didPerform = $0.ledger.performOne(now: completion.date, timeZone: completion.timeZone)
        }
        guard didPerform else { return nil }
        let count = previous + 1
        let remaining = model.fasting.ledger.remaining
        announce(PanelText.string("\(count) azaldı, kalan \(remaining)", arguments: [.integer(count), .integer(remaining)]))
        return completion
    }

    func undo(_ completions: [Completion]) {
        model.updateFasting { state in
            for completion in completions.reversed() {
                state.ledger.undo(now: completion.date, timeZone: completion.timeZone)
            }
        }
        announceRemaining()
    }

    func addToDebt(_ day: DayKey) {
        model.addFastToDebt(day)
        let remaining = model.fasting.ledger.remaining
        announce(PanelText.string("Borca eklendi, kalan \(remaining)", arguments: [.integer(remaining)]))
    }

    func markFasted(on day: DayKey) {
        announcingChange { _ = model.markFast(.fasted, on: day) }
    }

    /// Gün işaretlendi ve borca bağlı değilse `true`; çağıran borç sorusunu açar.
    func markMissed(on day: DayKey) -> Bool {
        let wasLinked = model.fasting.log.linkedDays.contains(day)
        return model.markFast(.missed, on: day) && !wasLinked
    }

    func clearMark(on day: DayKey) {
        announcingChange { model.clearFastMark(on: day) }
    }

    private func announcingChange(_ change: () -> Void) {
        let before = model.fasting.ledger.remaining
        change()
        if model.fasting.ledger.remaining != before { announceRemaining() }
    }

    private func announceRemaining() {
        let remaining = model.fasting.ledger.remaining
        announce(PanelText.string("Kalan kaza orucu: \(remaining)", arguments: [.integer(remaining)]))
    }

    private func announce(_ text: String) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        AccessibilityNotification.Announcement(text).post()
    }
}

/// Ramazan'da bugünün "Tuttum" / "Tutmadım" seçimi ve borca ekleme sorusu (KO-FR-021…024, IB-FR-012).
struct FastingTodayView: View {
    let model: AppModel
    let today: CivilDate
    let now: Date
    let atmosphere: Atmosphere

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isAskingDebt = false

    private var day: DayKey { DayKey(today) }
    private var timeZone: TimeZone { model.activeTimeZone }
    private var actions: FastingActions { FastingActions(model: model) }

    var body: some View {
        let mark = model.fasting.log.marks[day]
        let maghrib = model.settings.safeSchedule()?.day(now)[.aksam]
        let canMarkFasted = FastingLog.canMark(.fasted, on: day, now: now, maghrib: maghrib, timeZone: timeZone)
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let capsules = isLarge ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        let row = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))

        VStack(alignment: .leading, spacing: 10) {
            capsules {
                capsuleButton(
                    title: PanelText.string("Tuttum"),
                    isSelected: mark == .fasted,
                    isEnabled: canMarkFasted,
                    identifier: "fasting.today.fasted"
                ) {
                    if mark == .fasted { actions.clearMark(on: day) } else { actions.markFasted(on: day) }
                }
                capsuleButton(
                    title: PanelText.string("Tutmadım"),
                    isSelected: mark == .missed,
                    isEnabled: true,
                    identifier: "fasting.today.missed"
                ) {
                    if mark == .missed {
                        actions.clearMark(on: day)
                    } else if actions.markMissed(on: day) {
                        isAskingDebt = true
                    }
                }
            }

            if !canMarkFasted, let maghrib {
                let iftarClock = PrayerTimeFormat.clockString(for: maghrib, timeZone: timeZone)
                Text(PanelText.string("“Tuttum” iftar vaktinde açılır, \(iftarClock).", arguments: [.text(iftarClock)]))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
            }

            if mark != nil, !isAskingDebt {
                row {
                    if mark == .missed {
                        if model.fasting.log.linkedDays.contains(day) {
                            Text(PanelText.string("Kaza borcuna eklendi"))
                                .font(.footnote)
                                .foregroundStyle(atmosphere.inkSecondary)
                        } else {
                            FastingTextButton(title: PanelText.string("Borca ekle"), atmosphere: atmosphere) {
                                actions.addToDebt(day)
                            }
                            .accessibilityIdentifier("fasting.addToDebt")
                        }
                    }
                    if !isLarge { Spacer() }
                    FastingTextButton(title: PanelText.string("İşareti kaldır"), atmosphere: atmosphere) {
                        actions.clearMark(on: day)
                    }
                    .accessibilityIdentifier("fasting.today.clear")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fastingDebtQuestion(for: day, isPresented: $isAskingDebt, model: model)
    }

    private func capsuleButton(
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
                        Capsule().strokeBorder(isEnabled ? atmosphere.accent : atmosphere.separator, lineWidth: 1.5)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

struct FastingTextButton: View {
    let title: String
    let atmosphere: Atmosphere
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(atmosphere.accent)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// "Kaza borcuna eklensin mi?" sorusu; yanıtsız kapanış borcu değiştirmez (KO-FR-022).
    func fastingDebtQuestion(for day: DayKey?, isPresented: Binding<Bool>, model: AppModel) -> some View {
        alert(PanelText.string("Kaza borcuna eklensin mi?"), isPresented: isPresented, presenting: day) { day in
            Button(PanelText.string("Borca ekle")) { FastingActions(model: model).addToDebt(day) }
            Button(PanelText.string("Şimdi değil"), role: .cancel) {}
        } message: { day in
            let dayMonth = FastingView.format(CivilDate(day), timeZone: model.activeTimeZone, pattern: "d MMMM")
            Text(PanelText.string("\(dayMonth) için kalan sayı 1 artar.", arguments: [.text(dayMonth)]))
        }
    }
}
