# Görevler: 009 — Namaz ve kaza takibi (#32)

`[T]` = önce test yazılır (Anayasa V). `[P]` = paralel çalışabilir (ayrık dosya kümeleri).

## Faz 0 — Kararlar
- [x] NT-T01 Açık sorular 5–6 için kullanıcı kararını al, spec'i güncelle (4 görsel taslakla NT-T03'te)
- [ ] NT-T02 Açık sorular 1–3 (vitir, kaza hesaplama, vaktinde/kaza ayrımı) için ilmi inceleme (#39'a ekle), kararları spec'e işle
- [ ] NT-T03 Görsel taslak (ana ekran işaret alanı, takip, kaza, ayarlar) — orkestratör hazırlar, kullanıcı onaylar

## Faz A — HuzurKit çekirdeği
- [x] NT-T10 [T] `ObligatoryPrayer` ve `Prayer` eşlemesi (`imsak → sabah`, `gunes → nil`)
- [x] NT-T11 [T] `DayKey` + `PrayerLog`: toggle, saat dilimi değişimi, `canMark`, `prune(400)` — NT-FR-010…014, NT-NFR-003, AC-2, AC-3, AC-6
- [x] NT-T12 [T] `QadaLedger`: set, performOne, undo, ay sayacı — NT-FR-020…022, NT-FR-031, AC-4
- [x] NT-T13 [T] `PrayerStats`: 7/30 gün, `trackingStartedOn` paydası — NT-FR-030, AC-5
- [x] NT-T14 [T] `TrackingStore`: App Group anahtarı, Codable geri uyum, `deleteAll` — NT-FR-001, 002

## Faz B — Uygulama [P]
- [ ] NT-T20 `AppModel` takip durumu, kaydetme, açılışta prune
- [ ] NT-T21 `HomeView` vakit satırı işaret alanı ve "Namaz takibi" satırı — NT-FR-010, 011, AC-1, AC-2
- [ ] NT-T22 `PrayerTrackingView`: gün seçici, işaretleme, istatistik — NT-FR-012, 030
- [ ] NT-T23 `QadaView` — NT-FR-020…022, 031
- [ ] NT-T24 `PrayerTrackingSettingsView` ve kök Ayarlar satırı — NT-FR-001, 002
- [ ] NT-T25 Metinleri String Catalog'a ekle — NT-NFR-004

## Faz D — Doğrulama
- [ ] NT-T40 `swift test` + `xcodebuild` (App + Widgets)
- [ ] NT-T41 [T] UI testi: tarih enjeksiyonuyla (`App/Sources/Debug/UITestSupport.swift`) işaretleme ve vakit girişi kontrolü — AC-1, AC-2
- [ ] NT-T42 Erişilebilirlik denetimi: VoiceOver, AX5, koyu mod — NT-NFR-002
- [ ] NT-T43 Gizlilik taraması: yeni ağ çağrısı/izin/SDK/metrik yok — NT-NFR-001, AC-7
