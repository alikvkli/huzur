# Plan 002: Arayüz yeniden tasarımı

## Mimari
- **`Shared/Atmosphere.swift`** (App ve Widgets hedeflerinde derlenir, SwiftUI):
  - `struct Atmosphere { top, bottom, ink, inkSecondary, accent: Color; var background: LinearGradient }`
  - `static func `for`(_ prayer: Prayer, colorScheme: ColorScheme) -> Atmosphere`
  - `View.atmosphereBackground(_:)` yardımcısı
- **`Shared/Typography.swift`**: `HuzurFont` sabitleri (heroName, heroClock, verse, reference, rowName, rowTime). Ölçeklenebilirlik için `Font.system(_:design:weight:)` text style tabanlı tanımlanır; sabit punto yalnızca widget'larda.
- **HuzurKit (SwiftUI'den bağımsız, test edilir):**
  - `RemainingTimeFormatter.string(from: Date, to: Date) -> String` (UX-FR-010)
  - `DailyItem.fits(maxCharacters:) -> Bool` (UX-FR-033)
  - `NotificationPlanner` metinleri (UX-FR-043); konum adı `settings.location?.name`'den alınır, public API değişmez.
  - `AsrMethod.displayName` (UX-FR-042)
- **"Şu anki vakit":** `schedule.current(at:)`. İmsak öncesi gece yarısı dilimi yatsı sayılır; mevcut davranış korunur.

## Atmosfer paleti (hex)
| Vakit | Mod | top | bottom | ink | accent |
|---|---|---|---|---|---|
| imsak | her iki | #232B4A | #4A4468 | #F3F0EA | #E8C27A |
| güneş | açık | #F6EBDD | #EBD6BE | #2A2420 | #B5562E |
| güneş | koyu | #2A231D | #3A2E24 | #F2E8DC | #E39A6E |
| öğle | açık | #EEF2F0 | #D9E4E2 | #1D2A2A | #1F6B5C |
| öğle | koyu | #16201F | #22302E | #E6EEEC | #6FC1AA |
| ikindi | açık | #F3E6D0 | #E3C9A0 | #2E2417 | #9A5B13 |
| ikindi | koyu | #2A2116 | #3B2D1B | #F2E6D2 | #E0A85A |
| akşam | her iki | #3A2638 | #7A3E3A | #F7EDE6 | #F0B27A |
| yatsı | her iki | #0E1424 | #1C2540 | #E9ECF4 | #9FB4E8 |

- `inkSecondary` = ink, opaklık 0.72. Ayırıcı = ink, opaklık 0.12.
- Geçiş düşük kontrastlıdır (top → bottom). Yıldız, güneş illüstrasyonu, glassmorphism ve blur **yoktur**.
- Onboarding, sabit olarak imsak atmosferini kullanır.

## Ekran yapıları
**Ana ekran**
- Zemin: `ScrollView` üzerinde tam ekran atmosfer. Gezinme çubuğu gizli; özel üst satırda solda "İstanbul ⌄" düğmesi, sağda dişli.
- Kahraman alanı (sola hizalı, üstten 32pt):
  - "Sıradaki vakit" (footnote, inkSecondary)
  - vakit adı (serif, largeTitle)
  - saat (`.system(size: 64 @ScaledMetric, weight: .light)`, monospacedDigit)
  - kalan süre (body, inkSecondary)
- Altta tarih (footnote) ve 6 satır. Satır yüksekliği ≥ 44pt; ayırıcı 0.5pt.
  - Şu anki satır: solda 3pt accent çubuk, ad ve saat semibold.
  - Geçmiş satırlar: opaklık 0.5.
- Günün ayeti ve hadisi: bölüm etiketi (footnote, inkSecondary), metin (serif, title3, satır aralığı 4), künye (footnote) ve "Paylaş" metin düğmesi (footnote, accent değil, ink).
- Güncelleme: `TimelineView(.everyMinute)`.

**Onboarding:** `TabView(.page)` yerine iki adımlı durum makinesi. Düğmeler şöyle:
- Birincil: tam genişlik, accent zemin, ink'e kontrast metin, 14pt köşe.
- İkincil: metin düğmesi.

**Ayarlar:** Sistem `Form` korunur. Bölümler UX-FR-022 sırasındadır. Başlık ve satırlarda dekoratif `Label` ikonu kullanılmaz.

**Widget'lar:** `containerBackground(for: .widget) { atmosphere.background }`.
- Kalan süre için: `Text(nextDate, format: .reference(to: entry.date ... ))`. iOS 18 `SystemFormatStyle.DateReference` derlenmezse `Text(nextDate, style: .relative)` kullanılabilir.
- Dairesel ilerleme için: `ProgressView(timerInterval: current...next, countsDown: false)` ile `.progressViewStyle(.circular)`.

## Görev bölümü (orkestrasyon)
- **Faz A** (tek görev): HuzurKit değişiklikleri ve testleri, `Shared/Atmosphere.swift`, `Shared/Typography.swift`.
- **Faz B ∥ Faz C** (A bittikten sonra, ayrık dosya kümeleri):
  - **B:** `App/Sources/Views/*`
  - **C:** `Widgets/Sources/*`
- Her faz orkestratör tarafından `swift test` ve `xcodebuild` ile doğrulanır.
