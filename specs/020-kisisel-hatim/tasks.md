# Görevler 020: Kişisel hatim ve mukabele (#225)

`[T]` = önce test. `[P]` = paralel yürüyebilir. Önkoşul: KO-T14 ve KO-T20.

## Faz 0: Kararlar
- [x] HT-T01 Görsel taslak (hatim ekranı, başlatma, ana ekran satırı, ayarlar) ve kullanıcı onayı
- [x] HT-T02 Açık soru 1 #39'a eklendi; karar yayından önce spec'e işlenecek

## Faz A: VakitKit
- [x] HT-T10 [T] `Hatim` modeli, işaretleme, toplu işaretleme ve geri al: HT-FR-010, 011, AC-7
- [x] HT-T11 [T] `HatimPlan`: HT-FR-004, 015, 020…025, AC-3…AC-6, AC-9, AC-13
- [x] HT-T12 [T] `HatimStore`: tür sınırı, bitirme, geçmiş, silme, Codable geri uyum: HT-FR-001…003, 005, 012…014, 040, 041, HT-NFR-003, 005, AC-1, AC-2, AC-8
- [x] HT-T13 [T] `HatimReminders` ve planlayıcı bütçesi: HT-FR-030…035, AC-10, AC-11

## Faz B: Uygulama
- [x] HT-T20 `AppModel` durumu ve bütün plan çağrıları: HT-FR-030, 040, 042
- [x] HT-T21 [P] `JuzGrid` ve `HatimView`: HT-FR-010…012, 015, 020…026
- [x] HT-T22 [P] `HatimStartView` ve `HatimHistoryView`: HT-FR-001…005, 013, 014
- [x] HT-T23 [P] Ayarlar ekranı, ana ekran ve ayar satırları: HT-FR-030, 040…042
- [x] HT-T24 Bildirim kategorisi, bildirimden ekran açma, `.replaySuspended()`: HT-FR-033, HT-NFR-002, AC-12
- [x] HT-T25 Metinler: String Catalog (TR, EN), `seed/copy.json`, test paketi: HT-NFR-005
- [x] HT-T26 Gizlilik politikası, `site`, App Store metni: HT-NFR-002

## Faz C: Doğrulama
- [x] HT-T40 `swift test`, App + Widgets `xcodebuild`
- [x] HT-T41 [T] UI testi: başlatma, işaretleme, bitirme, kapatıp açma: AC-1, AC-7, AC-8, AC-12
- [x] HT-T42 Erişilebilirlik: VoiceOver, AX5, koyu mod: HT-NFR-004
- [x] HT-T43 Gizlilik taraması: ağ, metrik, log ve izin eklenmemiş: HT-NFR-001
