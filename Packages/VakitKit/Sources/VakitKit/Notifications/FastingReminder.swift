import Foundation

/// Ramazan öncesi kişisel oruç takibi hatırlatıcısı üreticisi. (KO-FR-030…032)
public enum FastingReminder: Sendable {
    /// Takip ve hatırlatma açık, borç > 0 ve an henüz geçmemişse Ramazan'dan 30 gün önce 10.00'a kurar. (AC-7)
    public static func make(
        state: FastingState,
        now: Date,
        calendar: RamadanCalendar,
        timeZone: TimeZone
    ) -> PersonalReminder? {
        guard state.enabled, state.reminderEnabled, state.ledger.remaining > 0 else { return nil }
        let next = calendar.nextPeriod(after: now, timeZone: timeZone)
        let reminderDay = next.start.adding(days: -30)
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        guard let fireDate = gregorian.date(from: DateComponents(
            year: reminderDay.year,
            month: reminderDay.month,
            day: reminderDay.day,
            hour: 10,
            minute: 0,
            second: 0
        )), fireDate > now else {
            return nil
        }
        return PersonalReminder(
            id: "fasting-\(next.start)",
            kind: .fasting,
            fireDate: fireDate,
            title: PanelText.string("Ramazan'a 30 gün kaldı"),
            body: PanelText.string("Oruç takibine göz atmak ister misiniz?")
        )
    }
}
