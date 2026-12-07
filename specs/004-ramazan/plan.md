# Plan 004: Ramazan / imsakiye modu

## Mimari

### HuzurKit (SwiftUI'den bağımsız, `swift test` ile test edilir)
- **`Ramadan/RamadanCalendar.swift`**
  - `struct RamadanPeriod: Sendable, Hashable { hijriYear: Int; start: DateComponents; end: DateComponents; source: Source; isEstimated: Bool }`. `Source` değerleri `.bundled` ve `.ummAlQura`.
  - `struct RamadanCalendar { init(bundled: [RamadanPeriod], offsetDays: Int) ; func period(containing date: Date, timeZone: TimeZone) -> RamadanPeriod?; func nextPeriod(after:) -> RamadanPeriod? ; func dayNumber(for date: Date, ...) -> Int? }`
  - Gömülü kayıt bulunamazsa `Calendar(identifier: .islamicUmmAlQura)` ile `month == 9` aralığı bulunur. Tarihler kullanıcının saat dilimine göre yerel gün olarak ele alınır. Gece yarısı sınırı RM-FR-004'e göre belirlenir. Yöntem Diyanet değilse (ülkeden bağımsız) doğrudan Ümmü'l-Kura kullanılır (Kararlar 8).
- **`Ramadan/RamadanState.swift`**
  - `enum RamadanTarget { case sahurEnds(Date), iftar(Date) }`
  - `func target(at: Date, schedule: PrayerSchedule, period: RamadanPeriod) -> RamadanTarget?` (AC-4, AC-5)
- **`Ramadan/Imsakiye.swift`**
  - `struct ImsakiyeRow { day: Int; date: Date; times: DayPrayerTimes }`
  - `func imsakiye(for: RamadanPeriod, schedule:) -> [ImsakiyeRow]`. `PrayerSchedule.days(from:count:)` yeniden kullanılır (RM-NFR-003).
- **`Resources/ramadan_tr.json`**: `[{ "hijriYear": 1448, "start": "2027-02-08", "end": "2027-03-09", "source": "Diyanet, <belge>", "reviewed": false }]`. Tarihler örnektir; gerçek değerler Diyanet'in resmi imsakiyesinden girilir ve #39 onayıyla `reviewed: true` olur (Kararlar 7). `reviewed == false` kayıtlar yüklenmez, onların yerine Ümmü'l-Kura tahmini kullanılır.
- **`UserSettings`** (public API'ye ekleme; App ve Widgets derlemesi de doğrulanır):
  - `ramadanModeEnabled = true`
  - `ramadanOffset: [Int: Int]` (hicri yıl → −1…+1)
  - `ramadanModeDisabledYear: Int?`
  - `sahurReminderMinutes: Int = 0` (0 = kapalı)
  - `sahurPromptShown: Bool = false` (RM-FR-036; soru bir kez gösterilir)
  - Codable geriye uyumlu olmalıdır: eksik anahtarlar varsayılan değeri alır.
- **`NotificationPlanner`**
  - Yeni `Kind.sahur`, önceliği 1. `reminder` 2'ye, `ayet`/`hadis` 3'e, `fallback` 4'e kayar.
  - `plan(...)` çekirdeği bir `ramadan: (Date) -> Int?` kapanışı alır: o gün Ramazan ise gün numarasını, değilse `nil` döner. Akşam ve İmsak metinleri gün bazında değişir (RM-FR-030, 031, 034).
  - Sahur adayı İmsak − `sahurReminderMinutes` anında üretilir. id: `sahur-<yyyyMMdd>`.
  - Bütçe ve yedek mantığı değişmez.
- **Metinler:** Ramazan metinleri `RamadanCopy` içinde toplanır. Her metin bir `reviewed` bayrağı taşır. Onaysız metin için nötr karşılık döner (RM-FR-050, AC-9).

### App
- `AppModel`: `ramadanCalendar` ve `currentTarget`. Gün değişiminde ve ayar değişiminde yeniden hesaplanır.
- `HomeView`: mod etkinse kahraman alanı `RamadanHeroView`'e geçer. Altında gün satırı ve "İmsakiye" bağlantısı bulunur. İlk Ramazan gününde, `sahurPromptShown == false` iken bir kez sahur sorusu gösterilir (RM-FR-036).
- `Views/Ramadan/ImsakiyeView.swift`: `List` kullanılmaz, `ScrollView` + `LazyVStack` kullanılır. `ScrollViewReader` ile bugüne kaydırılır. `@Environment(\.dynamicTypeSize)` ≥ `.accessibility1` olunca dar düzene geçer.
- `Views/Settings/RamadanSettingsView.swift`: mod aç/kapa, başlangıç kaydırma (−1/0/+1, onay işaretli liste), sahur hatırlatması (Kapalı/30/45/60/90), "Akşam bildirimi kapalı" uyarı satırı. Kök Ayarlar'a özetli bir satır eklenir: "Ramazan · Açık". Kök Ayarlar'daki "İmsakiye" satırı Ramazan'a 30 gün kala ve Ramazan sürerken görünür (RM-FR-010).
- `NotificationScheduler`, `BackgroundRefresh`: plana Ramazan kapanışı geçirilir. Ramazan ayarı değişince plan yeniden kurulur.
- `LiveActivityController`: mod etkinse `ContentState`'e Ramazan hedefi yazılır, `staleDate` hedef saattir.

### Shared / Widgets
- `PrayerActivityAttributes.ContentState`'e opsiyonel `ramadanTarget: RamadanTargetKind?`, `ramadanDay: Int?` eklenir (Codable, opsiyonel; eski etkinliklerle uyumlu).
- `PrayerTimelineProvider`: mod etkinse girişler İmsak ve Akşam anlarında da oluşturulur. Ramazan sınırı ufka düşüyorsa sınır anında giriş eklenir.
- `NextPrayerWidget`, `PrayerLiveActivity`: hedef etiketi "İftar"/"Sahur sonu", saat, `WidgetRemainingText`, `ProgressView(timerInterval:)` (mevcut desen; `style: .timer` yok).

## Ramazan tespiti: karar özeti
| Durum | Kaynak | Arayüz notu |
|---|---|---|
| Gömülü ve onaylı kayıt var | `ramadan_tr.json` | yok |
| Gömülü kayıt yok ya da onaysız | Ümmü'l-Kura | "Tarihler tahminidir" |
| Kullanıcı kaydırması ≠ 0 | yukarıdaki + kaydırma | "Başlangıç 1 gün kaydırıldı" |

`islamicTabular` yalnızca testlerde sapma raporu için kullanılır.

## Bildirim bütçesi örneği
14 günlük ufukta günde 6 vakit, 6 hatırlatma, 1 sahur ve 2 içerik bulunur: 15 × 14 = 210 aday. 63 slot yaklaşık 4 günü kapsar (Ramazan dışında yaklaşık 4,5 gün). Kapsam kaybı yaklaşık yarım gündür ve yedek bildirim bunu karşılar. Bildirim durumu ekranındaki "… tarihine kadar planlı" cümlesi (UX-FR-023) zaten doğru tarihi gösterir.

## Riskler
- **Live Activity başlatma:** Ağ olmadığı için etkinlik ancak uygulama açıkken başlar. Kullanıcı iftar günü uygulamayı hiç açmazsa etkinlik eski kalır. `staleDate` ve dakikalık güncellenmeyen ama doğru saat gösteren tasarım (UX-FR-011) bu riski sınırlar.
- **Hicri sapma:** Gömülü veri yanlış girilirse 1 gün kayar. Bunu yıllık onay (#39) ve kullanıcı kaydırması karşılar.
- **Codable göçü:** Yeni `UserSettings` alanları eski kayıtları bozmamalıdır. Bunun için bir test yazılır.
