# Görevler: 008 — Zikirmatik (#31)

`[T]` = önce test yazılır (Anayasa V). `[P]` = paralel çalışabilir (ayrık dosya kümeleri).

## Faz 0 — Kararlar ve içerik
- [x] ZK-T01 Açık sorular 3, 5, 6 için kullanıcı kararını al, spec'i güncelle (4 görsel taslakla ZK-T03'te)
- [ ] ZK-T02 Gömülü zikir listesi, yazımlar ve hedefler için ilmi inceleme (#39'a ekle), onay sonrası `reviewed: true` — ZK-FR-020, Açık soru 1–2
- [ ] ZK-T03 Görsel taslak (sayaç, liste, düzenleme, widget, giriş noktası) — orkestratör hazırlar, kullanıcı onaylar

## Faz A — HuzurKit çekirdeği
- [x] ZK-T10 [T] `Dhikr`: artır/azalt/sıfırla, hedef ve tur, ad/hedef doğrulama — ZK-FR-002, 021, 024, AC-2, AC-3
- [x] ZK-T11 [T] `DhikrStore`: App Group anahtarı, Codable geri uyum, art arda `mutate` ile sayım kaybı yok — ZK-FR-004, 032, AC-1
- [x] ZK-T13 [T] `FeatureFlags.dhikr` / `FlagOverrides.dhikr`: eksikse `true`, `false` iken giriş/Ayarlar/widget gizli — ZK-FR-042
- [x] ZK-T12 [T] `DhikrCatalog` + `dhikr_tr.json`: yalnızca `reviewed: true`, varsayılanları geri yükleme — ZK-FR-020, 022, AC-5

## Faz B — Uygulama [P]
- [x] ZK-T20 `AppModel` zikir durumu, kaydetme, ön plana dönüşte yeniden yükleme — ZK-FR-023, 032
- [ ] ZK-T21 `DhikrCounterView`: dokunma alanı, haptikler, ekran kararmasını engelleme, VoiceOver — ZK-FR-001…005, 010…012, ZK-NFR-002
- [ ] ZK-T22 `DhikrListView` + `DhikrEditView` — ZK-FR-021…023
- [ ] ZK-T23 `HomeView` giriş noktası, `DhikrSettingsView` ve kök Ayarlar satırı — ZK-FR-040, 041
- [ ] ZK-T24 Metinleri String Catalog'a ekle — ZK-NFR-004

## Faz C — Widget [P]
- [ ] ZK-T30 `Shared/DhikrIntents.swift`: `IncrementDhikrIntent` (App + Widgets hedeflerinde derlenir) — ZK-FR-031
- [ ] ZK-T31 `DhikrWidget` (small, circular, rectangular) ve bundle kaydı — ZK-FR-030, AC-4

## Faz D — Doğrulama
- [ ] ZK-T40 `swift test` + `xcodebuild` (App + Widgets)
- [ ] ZK-T41 [T] UI testi: 100 dokunuş, yeniden açılış, hedef geçişi — AC-1, AC-2
- [ ] ZK-T42 Erişilebilirlik denetimi: VoiceOver, AX5, koyu mod — ZK-NFR-002
- [ ] ZK-T43 Gizlilik taraması: yeni ağ çağrısı/izin/SDK yok — ZK-NFR-001, AC-6
