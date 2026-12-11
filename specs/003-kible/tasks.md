# Görevler: 003 — Kıble pusulası (#30)

Kural: `[T]` = önce test yazılır. `[P]` = paralel yapılabilir.

## Faz A — Çekirdek (HuzurKit)
- [x] K-T01 [T] `Qibla.bearing(from:)` büyük daire + Kâbe sabiti — K-FR-001, K-FR-002, K-AC-1, K-AC-2
- [x] K-T02 [T] Kâbe yakınlığı (haversine, 1 km) — K-FR-003, K-AC-3
- [x] K-T03 [T] `relativeAngle` + `HeadingSmoother` — K-FR-011, K-FR-015, K-AC-4
- [x] K-T04 [T] `HeadingAccuracy.classify` — K-FR-012, K-AC-6
- [x] K-T05 [T] `AlignmentTracker` histerezis — K-FR-020…022, K-AC-5
- [x] K-T06 [T] `QiblaDirectionText` tarif + 10° dilim — K-FR-040, K-AC-7

## Faz B — Servis [P]
- [x] K-T10 `HeadingService` (true/magnetic, kalibrasyon, start/stop) — K-FR-010, K-FR-013, K-FR-014, K-FR-030
- [x] K-T11 `HeadingProviding` + DEBUG `FakeHeadingProvider` — K-FR-030, K-AC-9

## Faz C — Ekran [P]
- [x] K-T20 `QiblaView` durumları (needsCity, nearKaaba, noCompass, compass) — K-FR-004, K-FR-030…032, K-FR-051
- [x] K-T21 Haptik ve hizalı görünüm — K-FR-021, K-FR-022
- [x] K-T22 VoiceOver tarifi, kısıtlı duyuru, Dynamic Type, Reduce Motion — K-FR-040…042
- [x] K-T23 String Catalog metinleri — K-FR-052
- [x] K-T24 Pusula yeniden tasarımı: üst işaretçi, Kâbe işareti, dönüş yayı, talimat metni (#184) — K-FR-021, K-FR-023, K-FR-040, K-FR-051

## Faz D — Entegrasyon ve doğrulama
- [x] K-T30 `HomeView` giriş noktası + `NSLocationWhenInUseUsageDescription` — K-FR-050, K-FR-061
- [x] K-T31 `swift test` + `xcodebuild` (App + Widgets) + ağ/SDK taraması — K-AC-8, K-FR-060
- [x] K-T32 Simülatör ekran görüntüleri (fake başlık; hizalı/hizasız, açık/koyu, AX5) — K-AC-9
- [ ] K-T33 Cihazda manuel pusula kontrolü (bilinen yön, kalibrasyon uyarısı) — K-AC-9 — gerçek cihaz gerekir, açık
