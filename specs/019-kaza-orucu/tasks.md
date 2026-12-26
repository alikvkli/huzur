# Görevler 019: Kaza orucu takibi (#224)

`[T]` = önce test. `[P]` = paralel yürüyebilir.

## Faz 0: Kararlar
- [ ] KO-T01 Görsel taslak (oruç ekranı, ana ekran satırı, ayarlar) ve kullanıcı onayı
- [ ] KO-T02 Açık soru 1'i #39'a ekle; yayından önce kararı spec'e işle

## Faz A: VakitKit
- [ ] KO-T10 [T] `FastingLedger`: KO-FR-010…012, AC-2
- [ ] KO-T11 [T] `FastingLog`, `DayKey`/`CivilDate` dönüşümü, son biten Ramazan sorgusu: KO-FR-020, 021, 026, AC-3, AC-6
- [ ] KO-T12 [T] `FastingState` borç bağı kuralları: KO-FR-022…024, AC-4, AC-5
- [ ] KO-T13 [T] `FastingStore`: Codable geri uyum, budama, silme: KO-FR-001, 002, KO-NFR-003, 005, AC-10
- [ ] KO-T14 [T] Planlayıcıda kişisel hatırlatma girişi ve bütçe: KO-FR-030…033, AC-7, AC-8

## Faz B: Uygulama
- [ ] KO-T20 [T] `SessionRecording` askıya alma ve `.replaySuspended()`: KO-NFR-002, AC-9
- [ ] KO-T21 `AppModel` durumu ve bütün plan çağrıları: KO-FR-001, 003, 030
- [ ] KO-T22 [P] `FastingView`: KO-FR-010…013, 020…027, 032
- [ ] KO-T23 [P] Ayarlar ekranı, ana ekran ve ayar satırları: KO-FR-001…003, 030
- [ ] KO-T24 Bildirim kategorisi ve bildirimden ekran açma: KO-FR-030, 031
- [ ] KO-T25 Metinler: String Catalog (TR, EN), `seed/copy.json`, test paketi: KO-NFR-005
- [ ] KO-T26 Gizlilik politikası, `site`, App Store metni, Ekran kaydı metni, spec 018 FR-003: KO-NFR-002

## Faz C: Doğrulama
- [ ] KO-T40 `swift test`, App + Widgets `xcodebuild`
- [ ] KO-T41 [T] UI testi: tarih enjeksiyonuyla işaretleme, borca ekleme, ayrı aç/kapa: AC-1, AC-3, AC-4
- [ ] KO-T42 Erişilebilirlik: VoiceOver, AX5, koyu mod: KO-NFR-004
- [ ] KO-T43 Gizlilik taraması: ağ, metrik, log ve izin eklenmemiş: KO-NFR-001
