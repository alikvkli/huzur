import Foundation

/// Saniyesiz, aşağı yuvarlanmış Türkçe kalan süre biçimlendiricisi. (UX-FR-010, AC-1)
public enum RemainingTimeFormatter {
    public static func string(from now: Date, to target: Date) -> String {
        let remaining = target.timeIntervalSince(now)
        guard remaining >= 60 else { return String(localized: "1 dakikadan az") }
        let totalMinutes = Int(remaining.rounded(.down)) / 60
        if totalMinutes < 60 {
            return String(localized: "\(totalMinutes) dk sonra")
        }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return minutes == 0 ? String(localized: "\(hours) sa sonra") : String(localized: "\(hours) sa \(minutes) dk sonra")
    }

    /// VoiceOver için kısaltmasız Türkçe kalan süre: "2 saat 14 dakika sonra". (RM-NFR-002)
    public static func accessibilityString(from now: Date, to target: Date) -> String {
        let remaining = target.timeIntervalSince(now)
        guard remaining >= 60 else { return String(localized: "1 dakikadan az") }
        let totalMinutes = Int(remaining.rounded(.down)) / 60
        if totalMinutes < 60 {
            return String(localized: "\(totalMinutes) dakika sonra")
        }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return minutes == 0 ? String(localized: "\(hours) saat sonra") : String(localized: "\(hours) saat \(minutes) dakika sonra")
    }
}
