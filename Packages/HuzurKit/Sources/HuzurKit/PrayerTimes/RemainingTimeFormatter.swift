import Foundation

/// Saniyesiz, aşağı yuvarlanmış Türkçe kalan süre biçimlendiricisi. (UX-FR-010, AC-1)
public enum RemainingTimeFormatter {
    public static func string(from now: Date, to target: Date) -> String {
        let remaining = target.timeIntervalSince(now)
        guard remaining >= 60 else { return PanelText.string("1 dakikadan az") }
        let totalMinutes = Int(remaining.rounded(.down)) / 60
        if totalMinutes < 60 {
            return PanelText.string("\(totalMinutes) dk sonra", arguments: [.integer(totalMinutes)])
        }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return minutes == 0 ? PanelText.string("\(hours) sa sonra", arguments: [.integer(hours)]) : PanelText.string("\(hours) sa \(minutes) dk sonra", arguments: [.integer(hours), .integer(minutes)])
    }

    /// VoiceOver için kısaltmasız Türkçe kalan süre: "2 saat 14 dakika sonra". (RM-NFR-002)
    public static func accessibilityString(from now: Date, to target: Date) -> String {
        let remaining = target.timeIntervalSince(now)
        guard remaining >= 60 else { return PanelText.string("1 dakikadan az") }
        let totalMinutes = Int(remaining.rounded(.down)) / 60
        if totalMinutes < 60 {
            return PanelText.string("\(totalMinutes) dakika sonra", arguments: [.integer(totalMinutes)])
        }
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        return minutes == 0 ? PanelText.string("\(hours) saat sonra", arguments: [.integer(hours)]) : PanelText.string("\(hours) saat \(minutes) dakika sonra", arguments: [.integer(hours), .integer(minutes)])
    }
}
