# Görevler 021: İbadet sekmesi (#227)

Önkoşul: HT-T20…T25 ve KO-T42 düzeltmeleri dala alınmış olmalı.

## Faz 0
- [x] IB-T01 Taslak, ad ve kullanıcı onayı

## Faz A: Gezinme
- [x] IB-T10 [T] `MainTab.worship`, `dhikr` göçü, görünürlük: IB-FR-001…004, AC-5, AC-9
- [x] IB-T11 [T] `WorshipRoute`, bildirim ve widget hedefleri: IB-FR-005, 021, AC-6, AC-7

## Faz B: Ekran
- [x] IB-T20 `WorshipView`, `WorshipSection`, namaz bölümü: IB-FR-006, 010
- [x] IB-T21 Oruç bölümü ve ortak bileşen: IB-FR-011, 012, 016
- [x] IB-T22 Hatim bölümü: IB-FR-013, 014, 016
- [x] IB-T23 Zikirmatik bölümü: IB-FR-015
- [x] IB-T24 Vakitler'den satırların kaldırılması, özellik turu: IB-FR-020, 022
- [x] IB-T25 Metinler (TR, EN, seed, test paketi) ve gizlilik metinleri: IB-NFR-001, 005

## Faz C: Doğrulama
- [x] IB-T40 `swift test`, App + Widgets `xcodebuild`
- [x] IB-T41 [T] `IbadetUITests` ve taşınan mevcut UI testleri
- [x] IB-T42 Opus 5.6 arayüz denetimi; VoiceOver, AX5, koyu mod: IB-NFR-003, 004
- [x] IB-T43 Gizlilik taraması ve AC-8: IB-NFR-001, 002

## Faz D: Yeni düzen (#233)
- [x] IB-T50 Bölüm zeminleri, vakit yayı, yan yana bölümler, gruplar Hatim içinde, dua simgesi: IB-FR-004, 010, 013, 014
- [x] IB-T51 UI testleri ve Opus 5.6 arayüz denetimi (AX boyları, VoiceOver, koyu temalar)

## Faz: İkili kart (#258)
- [x] IB-T60 Zikirmatik ve Oruç ikili kart, `ibadet` sekme simgesi: IB-FR-004, 011, 015
- [ ] IB-T61 Mac'te App + Widgets `xcodebuild`, `IbadetUITests`, açık/koyu ve AX5 denetimi
