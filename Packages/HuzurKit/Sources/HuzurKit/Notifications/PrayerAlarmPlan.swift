/// Planı alarm ve bildirim olarak ikiye ayıran saf kural. (AK-FR-004, AK-FR-005)
public enum PrayerAlarmPlan {
    /// Aynı anda kurulan en fazla alarm. Apple sayı yayınlamaz; aşan girişler bildirim olarak kalır.
    public static let alarmBudget = 12

    /// - Returns: `alarms`: alarm olarak kurulacak en yakın `budget` adet vakit girişi.
    ///            `notifications`: geri kalan her şey (bir giriş asla iki listede birden olmaz).
    public static func split(
        plan: [PlannedNotification],
        alarmPrayers: Set<Prayer>,
        budget: Int = alarmBudget
    ) -> (alarms: [PlannedNotification], notifications: [PlannedNotification]) {
        guard !alarmPrayers.isEmpty, budget > 0 else { return ([], plan) }
        let candidateIDs = plan
            .filter { item in
                guard item.kind == .prayer, let prayer = item.prayer else { return false }
                return alarmPrayers.contains(prayer)
            }
            .sorted { $0.fireDate < $1.fireDate }
            .prefix(budget)
            .map(\.id)
        let chosen = Set(candidateIDs)
        let alarms = plan.filter { chosen.contains($0.id) }.sorted { $0.fireDate < $1.fireDate }
        let notifications = plan.filter { !chosen.contains($0.id) }
        return (alarms, notifications)
    }
}
