# Görevler 022: Hatim grubu (#230)

`[T]` = önce test. `[P]` = paralel yürüyebilir. Faz 0 bitmeden kod yazılmaz.

## Faz 0: Kararlar
- [ ] HG-T00 Spec onayı ve açık soru 1'in kararı
- [ ] HG-T01 Anayasa I ve VI değişikliği
- [ ] HG-T02 Sözleşme §11 (v1.5)
- [ ] HG-T03 Görsel taslak (katıl, rıza, grup, dağıt, grup bilgisi, İbadet satırı) ve kullanıcı onayı

## Faz A: API (`huzur-admin-api`)
- [ ] HG-T10 [T] Şema, grup kurma, önizleme, katılma, kod yenileme: HG-FR-001…008, HG-NFR-003, 005, AC-6
- [ ] HG-T11 [T] Cüz alma, verme, aktarma, bırakma, okuma: HG-FR-010…013, 020, 021, AC-1…AC-3
- [ ] HG-T12 [T] Turlar, süre, ayrılma, çıkarma, devretme, silme, temizlik: HG-FR-024, 030…033, 040…043, AC-5, AC-8, AC-12
- [ ] HG-T13 [T] Yetki, log ve hız sınırı testleri: HG-NFR-001, 004…006, AC-4
- [ ] HG-T14 İçerik süzme, bildirim uçları ve `hatimGroups` bayrağı: HG-NFR-008, 010

## Faz B: iOS
- [ ] HG-T20 [T] [P] VakitKit modeli, istemci, önbellek, çevrimdışı kuyruk: HG-FR-060…062, AC-7
- [ ] HG-T21 [T] [P] Hatırlatma ve paylaşım metni: HG-FR-023, 050…052, AC-9
- [ ] HG-T22 Kurma, katılma, rıza, evrensel bağlantı, `site` sayfası: HG-FR-001…006, HG-NFR-002, AC-10, AC-11
- [ ] HG-T23 [P] Grup ekranı ve cüz eylemleri: HG-FR-010…014, 030, 060, 061
- [ ] HG-T24 [P] Dağıtma ve grup bilgisi: HG-FR-008, 020…024, 031, 032, 040…042
- [ ] HG-T25 İbadet ve Hatim girişleri, ayarlar, kayıt durdurma: HG-NFR-007, 010, 011
- [ ] HG-T26 Metinler (TR, EN), gizlilik politikası, `site`, App Store metni ve etiketi: HG-NFR-001, 002, 015

## Faz C: Panel (`huzur-admin-web`)
- [ ] HG-T30 [P] Bildirilen gruplar listesi ve silme: HG-NFR-008

## Faz D: Doğrulama
- [ ] HG-T40 API testleri, `swift test`, App + Widgets `xcodebuild`
- [ ] HG-T41 [T] İki cihazla uçtan uca: katılma, eşzamanlı alma, dağıtma, çevrimdışı, sunucu kapalıyken uygulama: HG-NFR-014, AC-1, AC-2, AC-7
- [ ] HG-T42 Erişilebilirlik ve arayüz denetimi: HG-NFR-012
- [ ] HG-T43 Gizlilik taraması: ağ, log, metrik, oturum kaydı: HG-NFR-001, 004, 007, HG-FR-062
- [ ] HG-T44 Hukuk görüşü (açık soru 2) ve yük testi

## Faz E: Android (`huzur-android`)
- [ ] HG-T50 Aynı sözleşmeyle Android: HG-NFR-013. Ayrı issue açılır.
