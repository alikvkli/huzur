# Plan 003: Kıble pusulası

## Mimari
**HuzurKit (`Sources/HuzurKit/Qibla/`, saf, `swift test` ile test edilir; CoreLocation import edilmez):**
- `Qibla.kaaba: Coordinates` — (21.4225, 39.8262).
- `Qibla.bearing(from: Coordinates) -> QiblaResult` — `enum QiblaResult { case bearing(Double), nearKaaba }` (K-FR-001…003). Mesafe haversine ile, eşik 1 km.
- `Qibla.relativeAngle(qibla:heading:) -> Double` — (−180, 180] aralığında; + = sağ (K-FR-011).
- `HeadingSmoother` — sin/cos bileşenleri üzerinden üstel ortalama, α = 0.2 (K-FR-015).
- `HeadingAccuracy.classify(_ degrees: Double) -> .good / .weak / .unreliable` (K-FR-012).
- `AlignmentTracker` — giriş 5°, çıkış 8° histerezisli durum makinesi; `update(relative:accuracy:) -> AlignmentEvent?` (`.entered` / `.exited`) (K-FR-020…022).
- `QiblaDirectionText.describe(relative:) -> String` ve `bucket(relative:) -> Int` (10° dilim) (K-FR-040). Metin anahtarları String Catalog'dan gelir; HuzurKit `LocalizedStringResource` döndürür.

**App:**
- `Services/HeadingService.swift` — `@Observable`, `CLLocationManager` sarmalayıcı. `start()` / `stop()`, `headingFilter = 1`, `headingOrientation = .portrait`. `trueHeading` ≥ 0 ise onu, değilse `magneticHeading`'i yayar ve `isMagnetic` bayrağını tutar (K-FR-010). `shouldDisplayHeadingCalibration` → yalnızca güvenilmez ve oturumda ilk kez (K-FR-013). `headingAvailable()` false ise `.unavailable` durumu (K-FR-030).
- `HeadingProviding` protokolü; DEBUG'da `FakeHeadingProvider` (zamanla dönen başlık) simülatör önizlemesi için.
- Konum: mevcut `LocationService` ve `settings.location` yeniden kullanılır; yeni izin akışı yok; kıble ekranı açılınca yeni konum isteği yapılmaz (Q4; K-FR-004, K-FR-032).
- `Views/Qibla/QiblaView.swift` — durumlar: `.needsCity`, `.nearKaaba`, `.noCompass(bearing)`, `.compass(bearing, heading, accuracy)`.
  - `scenePhase` ve `onDisappear` ile `HeadingService.stop()` (K-FR-014).
  - Haptik: `.sensoryFeedback(.alignment, trigger: alignmentCount)` — yalnızca `.entered` olayında artar.
  - Ok dönüşü: `rotationEffect` + `.animation(reduceMotion ? nil : .easeOut(duration: 0.15))` (K-FR-042).
  - Erişilebilirlik: kadran + ok `accessibilityElement(children: .ignore)`, etiket "Kıble pusulası", değer tarif metni. Dilim değişince `AccessibilityNotification.Announcement`, 2 sn kısıtlı (K-FR-040).
  - AX boyutlarında kadran `ViewThatFits` ile küçülür (K-FR-041).
- `HomeView.topBar` — dişlinin soluna `Image(systemName: "location.north.line")` düğmesi, etiket "Kıble", `sheet` ile `QiblaView` (K-FR-050; Q1 kararı).
- `project.yml` — `NSLocationWhenInUseUsageDescription` metni (K-FR-061).

## Görsel
- Zemin `atmosphereBackground(Atmosphere.for(current, colorScheme))`.
- Kadran: `Circle().stroke(ink.opacity(0.12), 1pt)`, 12 çentik, üstte "K" (footnote). Ok: ince gövdeli tek uçlu çizgi, ink; hizalıda o anki vaktin accent rengi, kadran halkası değişmez (Q2; K-FR-051).
- Açı: `.system(size: 56 @ScaledMetric, weight: .light).monospacedDigit()`. Konum ve doğruluk satırları footnote, `inkSecondary`.
- Spec 002'deki kart/rozet/serif yasakları geçerli.

## Görev bölümü (orkestrasyon)
- **Faz A** (tek görev): HuzurKit `Qibla/` + testler (K-T01…K-T06).
- **Faz B ∥ Faz C** (A'dan sonra, ayrık dosyalar):
  - **B:** `App/Sources/Services/HeadingService.swift` + fake sağlayıcı.
  - **C:** `App/Sources/Views/Qibla/*` + String Catalog anahtarları.
- **Faz D:** `HomeView` giriş noktası + `project.yml` metni; doğrulama.
- HuzurKit public API'si genişlediği için App ve Widgets derlemesi doğrulanır (CLAUDE.md).
