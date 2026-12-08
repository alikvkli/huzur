import Foundation

/// Saniyesiz, aşağı yuvarlanmış Türkçe kalan süre biçimlendiricisi. (UX-FR-010, AC-1)
public enum RemainingTimeFormatter {
    public static func string(from now: Date, to target: Date) -> String {
        let remaining = target.timeIntervalSince(now)
        guard remaining >= 60 else { return "1 dakikadan az" }
        let totalMinutes = Int(remaining.rounded(.down)) / 60
        if totalMinutes < 60 {
            return "\(totalMinutes) dk sonra"
        }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return minutes == 0 ? "\(hours) sa sonra" : "\(hours) sa \(minutes) dk sonra"
    }

    /// VoiceOver için kısaltmasız Türkçe kalan süre: "2 saat 14 dakika sonra". (RM-NFR-002)
    public static func accessibilityString(from now: Date, to target: Date) -> String {
        let remaining = target.timeIntervalSince(now)
        guard remaining >= 60 else { return "1 dakikadan az" }
        let totalMinutes = Int(remaining.rounded(.down)) / 60
        if totalMinutes < 60 {
            return "\(totalMinutes) dakika sonra"
        }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return minutes == 0 ? "\(hours) saat sonra" : "\(hours) saat \(minutes) dakika sonra"
    }
}
