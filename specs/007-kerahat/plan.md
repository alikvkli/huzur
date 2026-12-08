# Plan 007: Kerahat vakti — hesaplama katmanı

## Mimari (yalnızca HuzurKit)
- **`Kerahat/Kerahat.swift`**
  - `enum KerahatKind { afterSunrise, beforeNoon, beforeSunset }`
  - `struct KerahatInterval { kind; start; end; contains(_:) }` — `[start, end)`.
  - `struct KerahatConfiguration { afterSunriseMinutes = 45; beforeNoonMinutes = 10; beforeSunsetMinutes = 45 }` — her varsayılanın yanında `// #39 ilmi inceleme bekliyor`. Codable; ileride remote config ile güncellenebilir.
  - `enum KerahatStatus { inside(KerahatInterval), outside(next: KerahatInterval?) }`
  - `struct KerahatCalculator`
    - `intervals(for: DayPrayerTimes) -> [KerahatInterval]` (KR-FR-001, 002, 004, 005)
    - `status(at:days:) -> KerahatStatus` — verilen günlerin aralıkları birleştirilir (KR-FR-003).
    - `status(at:schedule:)` — `PrayerSchedule.days` ile dün/bugün/yarın kullanılır; gece yarısı ve kutup yatsısı için `next(after:)` ile aynı desen.

## Kararlar
- İstiva için ayrı bir astronomik hesap yapılmaz; Öğle vakti istivanın sonu kabul edilir (Diyanet temkini dahil). Doğruluk #39'da gözden geçirilir.
- Kullanıcı yüzeyi yoktur; bu yüzden String Catalog'a metin eklenmez.

## Test
- `KerahatTests.swift` (Swift Testing): elle kurulan `DayPrayerTimes` ile sınır anları, çakışma, sıfır süre, bozuk sıra; `UserSettings.schedule()` ile İstanbul ve Tromsø.
