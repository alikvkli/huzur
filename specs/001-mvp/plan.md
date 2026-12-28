# Teknik Plan: 001 — Huzur MVP

Spec: [spec.md](spec.md) · Anayasa: [constitution.md](../../.specify/memory/constitution.md)

## 1. Teknoloji Seçimleri
| Konu | Seçim | Gerekçe |
|---|---|---|
| Dil / UI | Swift 6 (strict concurrency), SwiftUI | Modern, widget/Live Activity ile ortak kod |
| Min. iOS | 18.0 | Kilit ekranı widget'ları, interaktif widget'lar; AlarmKit `#available(iOS 26)` ile |
| Proje | XcodeGen (`project.yml`) | `.xcodeproj` diff çakışması yok, spec gibi okunabilir |
| İş mantığı | Yerel SPM paketi `HuzurKit` | `swift test` ile macOS'ta hızlı test (Anayasa V) |
| Vakit hesabı | Kendi NOAA tabanlı güneş algoritmamız | Sıfır bağımlılık, Diyanet temkinlerini tam kontrol |
| Kalıcılık | App Group `UserDefaults` (JSON Codable) | App + Widget + Live Activity paylaşımı; MVP için yeterli |
| Bildirim | `UNUserNotificationCenter` yerel bildirim | Sunucu yok, gizlilik, çevrimdışı |
| Arka plan | `BGAppRefreshTask` | Planı günlük yeniden doldurmak (FR-024) |
| Live Activity | ActivityKit (yerel başlat/güncelle) | Sunucusuz; Faz 2'de APNs push ile güncelleme |

## 2. Modül Yapısı
```
Packages/HuzurKit/                 ← saf Swift, UIKit'siz, %100 test edilebilir
  Sources/HuzurKit/
    PrayerTimes/
      Prayer.swift                 enum Prayer: imsak…yatsi
      CalculationMethod.swift      Diyanet, MWL, ISNA, UmmAlQura, Egypt (+ temkinler)
      SolarPosition.swift          NOAA: deklinasyon, zaman denklemi, saat açısı
      PrayerTimeCalculator.swift   FR-001…FR-005
      PrayerSchedule.swift         sonraki vakit, kalan süre
    Notifications/
      NotificationPlan.swift       PlannedNotification (id, tarih, tür, içerik, ses)
      NotificationPlanner.swift    FR-020…FR-023 (64 bütçe, öncelik, yedek)
    Content/
      DailyContent.swift           Verse / Hadith modelleri
      ContentRepository.swift      JSON yükleme, reviewed filtresi (FR-033)
      DailyContentSelector.swift   deterministik, tekrarsız seçim (FR-030)
    Settings/
      UserSettings.swift           Codable ayarlar
      SettingsStore.swift          App Group UserDefaults
    Resources/content_tr.json
App/Sources/                       ← SwiftUI app (iOS)
  HuzurApp.swift, AppModel.swift
  Services/ NotificationScheduler (UN* adaptörü), LocationService, BackgroundRefresh, LiveActivityController
  Views/ Onboarding, Home, Settings, NotificationHealth, CityPicker
Widgets/Sources/                   ← WidgetKit + ActivityKit extension
  HuzurWidgets.swift (bundle), NextPrayerWidget, DailyVerseWidget, PrayerLiveActivity
Shared/                            ← App + Widget ortak: PrayerActivityAttributes
```

## 3. Veri Modeli (özet)
```swift
struct Coordinates { latitude, longitude, elevation? }
enum Prayer: imsak, gunes, ogle, ikindi, aksam, yatsi
struct DayPrayerTimes { date, times: [Prayer: Date] }
struct PrayerPreference { enabled, reminderMinutes, sound }
struct UserSettings { location, method, asrMethod, adjustments[Prayer:Int], prefs[Prayer:PrayerPreference], verseTime, hadithTime, liveActivityEnabled }
struct DailyItem { id, kind (.ayet/.hadis), text, reference, reviewed }
struct PlannedNotification { id, fireDate, kind (.prayer/.reminder/.ayet/.hadis/.fallback), title, body, sound, interruption }
```

## 4. Kritik Algoritma: Bildirim Planlayıcı (FR-022/023)
1. `now`'dan itibaren `horizonDays` (vars. 14) gün için tüm adayları üret: vakit, hatırlatma, ayet, hadis. Geçmiş tarihlileri ele.
2. Adayları `(fireDate, priority)` ile sırala; priority: prayer=0, reminder=1, ayet/hadis=2.
3. İlk `budget − 1` (=63) adayı al.
4. Yedek bildirimi, seçilen son bildirimden 1 dk sonraya koy (FR-022): "Vakit bildirimlerinin devam etmesi için Huzur'u açın."
5. ID'ler deterministik: `"\(kind)-\(prayer)-\(yyyyMMdd)"` → yeniden planlamada `removeAll + add` idempotent.

Sonuç: 6 vakit + 6 hatırlatma + 2 içerik = günde 14 → ~4,5 gün garanti. `BGAppRefreshTask` + ön plana gelme ile her gün yenilenir; uygulama hiç açılmasa ve BG çalışmasa bile yedek bildirim kullanıcıyı uyarır (Muslim Pro'nun sessizce susma problemine çözüm).

## 5. Vakit Hesabı (FR-001…005)
- Julian gün → güneş deklinasyonu δ ve zaman denklemi EqT (NOAA).
- Öğle (transit) = 12 + TZ − λ/15 − EqT/60.
- Açı vakitleri: `H = acos((sin(α) − sin φ sin δ)/(cos φ cos δ))`; İmsak α=−18°, Yatsı α=−17°, gün doğ./bat. α=−0.833° (−0.0347·√h ile yükseklik düzeltmesi).
- İkindi: `α = acot(k + tan|φ−δ|)`, k=1 (standart) / 2 (Hanefi).
- Her vakit için δ ve EqT o vaktin yaklaşık saatinde yeniden hesaplanır (1 iterasyon) → ±1 dk doğruluk.
- Diyanet yöntemi (`SolarEphemeris.dailyAtMidnightUT`): δ ve EqT günde bir kez, tarihin 0h UT anında hesaplanır. Diyanet resmi takvimi (81 il × 365 gün, `DiyanetRegressionTests`) bu yaklaşımla %93,7 birebir, en fazla ±1 dk örtüşür; vakit-anı efemerisinde %67,5 ve ±2 dk idi (T-040).
- Yüksek enlem (FR-004):
  - Güneş doğmuyor/batmıyorsa (kutup günü/gecesi) 65° "en yakın enlem" ile yeniden hesaplanır.
  - İmsak/yatsı açısı tanımsızsa gece süresinin 1/7'si kullanılır.
  - |enlem| ≥ 45° ise `güneş − imsak` ve `yatsı − akşam` gecenin 1/7'si ile sınırlanır (yaz gecelerinde vakitlerin ertesi güne taşmasını ve ani sıçramayı önler). Türkiye (<42°) etkilenmez.
- Diyanet yönteminde rakım düzeltmesi uygulanmaz (`usesElevation: false`): resmi takvim rakımı hesaba katmaz. Diğer yöntemlerde uygulanır, negatif rakım 0 kabul edilir.
- Temkin + kullanıcı düzeltmesi eklenir, dakikaya yuvarlanır.

## 6. Widget / Live Activity
- `TimelineProvider`: bugünün ve yarının vakit geçişlerinde giriş; politika `.after(sonGiriş)`.
- Ayarlar App Group'tan okunur; widget kendi vakit hesabını `HuzurKit` ile yapar (ağ yok).
- Live Activity: `PrayerActivityAttributes.ContentState { nextPrayer, nextDate, verseSnippet }`; app ön plandayken + BG refresh'te güncellenir; `staleDate = nextDate`.

## 7. Test Stratejisi
| Katman | Araç | Kapsam |
|---|---|---|
| HuzurKit | Swift Testing (`swift test`) | AC-1…AC-6, sınır durumları (DST, yüksek enlem, gece yarısı) |
| App | XCTest UI (Faz 1 sonu) | Onboarding → ana ekran akışı |
| Manuel | Cihaz | 64 sınırı, sessiz mod, kilit ekranı widget |

## 8. Riskler
| Risk | Önlem |
|---|---|
| Diyanet ile ±2 dk sapma | 81 il için Diyanet resmi tablolarıyla regresyon testi (T-031) |
| BG refresh iOS tarafından seyrek çalıştırılır | Yedek bildirim + ön plan yenileme |
| Meal/hadis lisansı | Açık soru; yayın öncesi blokaj (Anayasa III) |
