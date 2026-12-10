import SwiftUI
import WidgetKit

@main
struct VakitWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextPrayerWidget()
        DayTimesWidget()
        DailyVerseWidget()
        DhikrWidget()
        PrayerLiveActivity()
    }
}
