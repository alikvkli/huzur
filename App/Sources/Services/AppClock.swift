import Foundation

/// Uygulamanın "şimdi"si. Debug UI testlerinde `-uiTestNow <ISO8601>` ile kaydırılabilir (RM-T41); üretimde `Date.now`.
public enum AppClock {
    public static var now: Date {
        #if DEBUG
        if let offset = UITestSupport.clockOffset {
            return Date.now.addingTimeInterval(offset)
        }
        #endif
        return Date.now
    }

    /// `TimelineView` gibi sistemden gelen anları enjekte edilen saate çevirir.
    public static func adjust(_ date: Date) -> Date {
        #if DEBUG
        if let offset = UITestSupport.clockOffset {
            return date.addingTimeInterval(offset)
        }
        #endif
        return date
    }
}
