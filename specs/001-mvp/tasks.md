# Görevler: 001 — Huzur MVP

Kural: Her görev bir gereksinime bağlıdır. `[T]` = önce test yazılır. `[P]` = paralel yapılabilir.

## Faz 0 — Kurulum
- [x] T-001 Proje iskeleti, XcodeGen `project.yml`, App Group, git
- [x] T-002 `HuzurKit` SPM paketi + test hedefi

## Faz 1 — Çekirdek (HuzurKit)
- [x] T-010 [T] `Prayer`, `CalculationMethod` (Diyanet temkinleri) — FR-002, FR-003
- [x] T-011 [T] `SolarPosition` NOAA algoritması — FR-001
- [x] T-012 [T] `PrayerTimeCalculator` + AC-1 (İstanbul), AC-5 (Tromsø) — FR-001, FR-004, FR-005
- [x] T-013 [T] `PrayerSchedule.next(after:)` — US-5
- [x] T-014 [T] İçerik modeli + `ContentRepository` (reviewed filtresi) — FR-033, AC-6
- [x] T-015 [T] `DailyContentSelector` deterministik/tekrarsız — FR-030, AC-4
- [x] T-016 [T] `NotificationPlanner` 64 bütçe, öncelik, yedek — FR-020…023, AC-2, AC-3
- [x] T-017 `UserSettings` + `SettingsStore` (App Group) — FR-003, FR-021, FR-031

## Faz 2 — Uygulama
- [x] T-020 `NotificationScheduler` (UN adaptörü, timeSensitive, kategori) — FR-020, FR-025
- [x] T-021 `LocationService` (when-in-use + significant change) — FR-010, FR-011
- [x] T-022 Onboarding: konum veya şehir seçimi — US-7
- [x] T-023 Ana ekran: vakit listesi, geri sayım, günün ayet/hadisi — US-1, US-4
- [x] T-024 Ayarlar: yöntem, ikindi, vakit başına bildirim/hatırlatma, içerik saatleri — US-8, FR-021, FR-031
- [x] T-025 `BGAppRefreshTask` ile yeniden planlama — FR-024
- [x] T-026 Bildirim sağlığı ekranı — FR-050

## Faz 3 — Widget & Live Activity
- [x] T-030 Kilit ekranı widget'ları (inline/circular/rectangular) — FR-040, FR-042
- [x] T-031 Ana ekran widget'ları (small/medium + ayet) — FR-041
- [x] T-032 Live Activity + Dynamic Island — FR-043

## Faz 4 — Yayın Öncesi (açık)
- [x] T-040 81 il merkezi için Diyanet resmi tablosuyla regresyon testi — NFR-002
- [ ] T-041 İçerik havuzunu 365+ ayet / 365+ hadise genişlet, ilmi kontrol (reviewed) — FR-030, Anayasa III
- [ ] T-042 Ezan ses kesitleri (≤30 sn, lisanslı) — FR-021
- [x] T-043 AlarmKit entegrasyonu (iOS 26+) — FR-026 (bkz. `specs/006-alarmkit`; cihaz denemesi AK-T08)
- [x] T-044 Paylaş + favoriler — FR-034
- [x] T-045 String Catalog, VoiceOver denetimi, Dynamic Type — NFR-005
- [x] T-046 UI testleri (onboarding → ana ekran)
- [ ] T-047 Uygulama ikonu, App Store metinleri, Privacy etiketi ("Data Not Linked to You" → Product Interaction; docs/privacy/app-privacy-etiketi.md)
- [ ] T-048 Cihaz üzerinde 64-sınır & sessiz mod manuel testi
- [ ] [#161](https://github.com/alikvkli/huzur/issues/161) Anonim kullanım istatistiği gönderimini ve paneldeki günlük raporu düzelt — `specs/005-remote-config`, RC-FR-052 ve RC-FR-053

## Faz 5 — Yol Haritası (spec 002+)
Kıble pusulası · Zikirmatik · Kaza takibi · Ramazan/imsakiye modu · Apple Watch · Kerahat uyarısı · Diyanet AwqatSalah API ile çevrimiçi doğrulama · APNs ile Live Activity güncelleme
