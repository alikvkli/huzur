import SwiftUI
import WidgetKit

@main
struct HuzurWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextPrayerWidget()
        DayTimesWidget()
        DailyVerseWidget()
        DhikrWidget()
        PrayerLiveActivity()
    }
}
