import Foundation

public enum HatimReminders: Sendable {
    public static func make(state: HatimState, now: Date, calendar: RamadanCalendar, timeZone: TimeZone) -> [PersonalReminder] {
        guard state.enabled, state.reminderEnabled else { return [] }
        let today = DayKey(date: now, timeZone: timeZone)
        let ongoing = state.active.filter { !$0.isComplete }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone

        func reminder(on day: DayKey, last: Bool) -> PersonalReminder? {
            let components = DateComponents(year: day.year, month: day.month, day: day.day,
                                            hour: state.reminderHour, minute: state.reminderMinute)
            guard let fire = gregorian.date(from: components), fire > now,
                  DayKey(date: fire, timeZone: timeZone) == day else { return nil }
            return PersonalReminder(
                id: (last ? "hatim-last-" : "hatim-daily-") + day.description,
                kind: .hatim, fireDate: fire,
                title: last ? PanelText.string("Hatminizin son günü") : PanelText.string("Bugünkü okumanız"),
                body: last ? PanelText.string("Kalan cüzlerinize bakmak ister misiniz?")
                           : PanelText.string("Hatminize kaldığınız yerden devam edebilirsiniz.")
            )
        }

        // HT-FR-033…035: Dar bütçede önce son günlere yer ayrılır.
        let ends = Set(ongoing.compactMap { HatimPlan.period(for: $0, calendar: calendar)?.end })
        var result = ends.sorted().compactMap { reminder(on: $0, last: true) }
        for offset in 0..<3 {
            let day = today.adding(days: offset)
            guard !ends.contains(day), let daily = reminder(on: day, last: false) else { continue }
            let pending = ongoing.contains { hatim in
                switch HatimPlan.status(for: hatim, today: day, calendar: calendar) {
                case .active(let plan): plan.todayRemaining > 0 || plan.carriedOver > 0
                case .open: day >= hatim.startedOn
                case .complete, .expired, .notStarted: false
                }
            }
            if pending { result.append(daily) }
        }
        return result
    }
}
