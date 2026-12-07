# Görevler: 004 — Ramazan / imsakiye modu (#33)

`[T]` = önce test yazılır (Anayasa V). `[P]` = paralel çalışabilir (ayrık dosya kümeleri).

## Faz 0 — Kararlar ve içerik
- [x] RM-T01 Açık sorular 1–9 için kullanıcı kararlarını al ve spec'i güncelle (kararlar 2026-12-07'de spec'e işlendi)
- [ ] RM-T02 Ramazan metinlerini ve `ramadan_tr.json` tarihlerini (Diyanet resmi imsakiyesinden) #39'a ekle, onay al — RM-FR-050, RM-FR-002

## Faz A — HuzurKit çekirdeği
- [x] RM-T10 [T] `RamadanCalendar`: gömülü kayıt, Ümmü'l-Kura yedeği, kaydırma, yönteme göre kaynak seçimi — RM-FR-001…003, AC-1, AC-2
- [x] RM-T11 [T] Sapma raporu testi (Ümmü'l-Kura / tabular / gömülü, 1448–1452) — AC-3
- [x] RM-T12 [T] `RamadanState.target(at:)`: gün sınırları, son gün ve ilk gün öncesi — RM-FR-004, RM-FR-020, AC-4, AC-5
- [x] RM-T13 [T] `Imsakiye`: 29/30 satır, `PrayerSchedule` ile birebir eşleşme, < 50 ms — RM-FR-010, RM-NFR-003, RM-NFR-004, AC-6
- [x] RM-T14 [T] `UserSettings` Ramazan alanları (`sahurPromptShown` dahil) ve eski kayıtların Codable ile çözülmesi — RM-FR-005, RM-FR-032, RM-FR-036
- [x] RM-T15 [T] `RamadanCopy` ve `reviewed` yedek metinleri — RM-FR-050, RM-FR-051, AC-9
- [x] RM-T16 [T] `NotificationPlanner`: `sahur` türü, öncelik sırası, gün bazlı İftar/İmsak metinleri, ufuk sınırı — RM-FR-030…035, AC-7, AC-8
- [x] RM-T17 `ramadan_tr.json` kaynağı ve yükleyici (yalnızca `reviewed: true` kayıtlar) — RM-FR-002 (1448–1452 taslak kayıtları `reviewed: false`; Diyanet tarihleri RM-T02 ile girilecek)

## Faz B — Uygulama [P]
- [x] RM-T20 `AppModel` Ramazan durumu ve yeniden hesaplama tetikleyicileri — RM-FR-004, RM-FR-034
- [x] RM-T21 Ana ekran `RamadanHeroView`, gün satırı, özel gün bilgi satırı, İmsakiye bağlantısı, ilk Ramazan gününde bir kez sahur sorusu — RM-FR-020, RM-FR-021, RM-FR-036, RM-FR-040, RM-FR-060
- [x] RM-T22 `ImsakiyeView`: vurgu, bugüne kaydırma, dar düzen, paylaşım — RM-FR-010…014
- [x] RM-T23 `RamadanSettingsView`, kök Ayarlar satırı ve İmsakiye satırı görünürlüğü (30 gün kala) — RM-FR-003, RM-FR-005, RM-FR-010, RM-FR-030, RM-FR-032
- [x] RM-T24 `NotificationScheduler` ve `BackgroundRefresh` entegrasyonu — RM-FR-033, RM-FR-034
- [x] RM-T25 Metinleri String Catalog'a ekle — RM-FR-051

## Faz C — Widget ve Live Activity [P]
- [x] RM-T30 `PrayerTimelineProvider`: İmsak/Akşam ve sınır girişleri — RM-FR-022
- [x] RM-T31 `NextPrayerWidget` Ramazan görünümleri (small, rectangular, inline, circular) — RM-FR-022, RM-FR-024
- [x] RM-T32 `PrayerActivityAttributes` opsiyonel alanları, `LiveActivityController`, `PrayerLiveActivity` — RM-FR-023, RM-FR-024

## Faz D — Doğrulama
- [x] RM-T40 `swift test` + `xcodebuild` (App + Widgets); kod taramasında `style: .timer` sıfır — AC-10
- [x] RM-T41 [T] UI testi: tarih enjeksiyonuyla (`UITestSupport`) Ramazan günü ana ekranı ve imsakiye — AC-5, AC-6
- [ ] RM-T42 Erişilebilirlik denetimi: VoiceOver etiketleri, AX5, kontrast, Hareketi azalt — RM-NFR-002, AC-11
- [ ] RM-T43 Simülatör ekran görüntüleri: sahur (gece) ve iftar öncesi (gündüz), açık ve koyu mod, widget ve Live Activity — AC-11
- [x] RM-T44 Gizlilik kontrolü: yeni ağ çağrısı, izin ya da SDK olmadığının taranması — RM-NFR-001
