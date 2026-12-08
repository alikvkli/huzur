# Plan 006: AlarmKit ezan alarmı

## Yerleşim (yalnızca App/)
- `App/Sources/Services/AlarmPreferences.swift` — vakit başına tercih (`Set<Prayer>`), app group `UserDefaults`.
- `App/Sources/Services/PrayerAlarmScheduler.swift`
  - `PrayerAlarmPlan.split(plan:alarmPrayers:budget:)` — saf bölücü: alarm adayları (en yakın `budget` adet) + kalan bildirimler.
  - `PrayerAlarmScheduler` (`@available(iOS 26)`) — `AlarmManager.shared` ile izin, tümünü iptal, `.fixed(date)` alarm kurma; kurulamayanları döndürür.
- `NotificationScheduler.apply(plan:timeZone:alarmPrayers:)` — önce alarmları kurar, kurulamayanları bildirim listesine geri ekler, sonra bildirimleri kurar. iOS < 26'da bölme yapılmaz.
- `AppModel` — `alarmPrayers`, `setAlarm(_:for:) async -> Bool`; `reschedule` tercihleri geçirir. `BackgroundRefresh` de tercihleri okur.
- `NotificationSettingsView` → `PrayerPreferenceDetailView` — `if #available(iOS 26)` bölümünde `Toggle` (başlık + tek cümle açıklama), izin reddinde açıklama metni.
- `project.yml` — `NSAlarmKitUsageDescription`.

## Kararlar
- Bütçe 12: Apple sayı yayınlamıyor; 2 güne yetecek kadar alarm (6 vakit × 2) yeterli, uygulama her açılış/arka plan yenilemesinde yeniden planlar. Sınır hatasında bildirim yedeği devrede.
- Tercih `HuzurKit.UserSettings`'e eklenmedi (paket bu işte dokunulmaz); ileride taşınabilir.
- Alarm durdurma için ek düğme/intent yok (sistem varsayılanı).
