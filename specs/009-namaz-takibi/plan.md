# Plan 009: Namaz ve kaza takibi

## Mimari

### HuzurKit (SwiftUI'den bağımsız, `swift test` ile test edilir)
- **`Tracking/ObligatoryPrayer.swift`** (yeni klasör `Packages/HuzurKit/Sources/HuzurKit/Tracking/`)
  - `enum ObligatoryPrayer: String, CaseIterable, Codable { case sabah, ogle, ikindi, aksam, yatsi }` (+ Açık soru 1 kararına göre `vitir` yalnızca kaza için).
  - `init?(_ prayer: Prayer)` — `Prayer.imsak → .sabah`, `.gunes → nil` (`PrayerTimes/Prayer.swift`). `var timeKey: Prayer` ters eşleme (vakit girişi kontrolü için).
- **`Tracking/PrayerLog.swift`**
  - `struct DayKey: Codable, Hashable, Comparable { year, month, day }` — `init(date:timeZone:)`; saat dilimi değişse de anahtar sabit (NT-FR-013, AC-3).
  - `struct PrayerLog: Codable { var days: [DayKey: Set<ObligatoryPrayer>]; var trackingStartedOn: DayKey? }`
  - `toggle(_:on:)`, `isPerformed`, `prune(keepingLast: 400, today:)` (NT-NFR-003, AC-6).
  - `func canMark(_ p: ObligatoryPrayer, on day: DayKey, now: Date, schedule: PrayerSchedule) -> Bool` — bugünse vakit girmiş olmalı, gelecek gün olamaz (NT-FR-011, 012, AC-2). `PrayerSchedule` (`PrayerTimes/PrayerSchedule.swift`) yeniden kullanılır.
- **`Tracking/QadaLedger.swift`**
  - `struct QadaLedger: Codable { var remaining: [ObligatoryPrayer: Int]; var performedThisMonth: [String: Int] }` — `set`, `performOne` (≥ 0), `undo` (NT-FR-020…022, AC-4). Ay anahtarı yerel `yyyy-MM`.
- **`Tracking/PrayerStats.swift`**
  - `func stats(log: PrayerLog, lastDays: Int, today: DayKey) -> [ObligatoryPrayer: (performed: Int, total: Int)]`; payda `trackingStartedOn`'dan öncesini saymaz (NT-FR-030, AC-5).
- **`Tracking/TrackingStore.swift`**
  - `struct TrackingState: Codable { enabled = false; log: PrayerLog; qada: QadaLedger }` — App Group `UserDefaults(suiteName: SettingsStore.appGroup)`, ayrı anahtar `tracking.state.v1` (`Settings/UserSettings.swift:149` deseni). `UserSettings`'e eklenmez. Eksik anahtarlar varsayılan alır.
  - `deleteAll()` (NT-FR-002).

### App
- `AppModel` (`App/Sources/AppModel.swift`): `tracking: TrackingState`, `TrackingStore`; değişiklikte kaydet. Açılışta `prune`.
- `HomeView` (`App/Sources/Views/HomeView.swift`): `prayerListSection` / `prayerRow` (`HomeView.swift:256`, `:290`) — `tracking.enabled` iken satır sonuna işaret alanı, `gunes` hariç; erişilebilirlik kimliği `home.prayerRow.<vakit>.check`. Liste altına "Namaz takibi" satırı (Açık soru 4).
- `App/Sources/Views/Tracking/PrayerTrackingView.swift`: gün seçici + beş vakit, 7/30 gün istatistiği, kaza satırı.
- `App/Sources/Views/Tracking/QadaView.swift`: vakit başına kalan, "1 kaza kıldım", sayı düzenleme, geri al, toplam.
- `App/Sources/Views/Settings/PrayerTrackingSettingsView.swift` + `SettingsView.swift` kök listeye "Namaz takibi · Kapalı/Açık" satırı (`SettingsSelectionRow` deseni).
- Metinler: String Catalog.

### Widgets
- Değişiklik yok (Kapsam dışı). Veri App Group'ta tutulduğu için ileride widget eklenebilir.

### Metrik
- `Remote/Metrics/MetricsCounter.swift`'e yeni sayaç **eklenmez** (NT-NFR-001, AC-7).

## Kararlar
- Kaza otomatik hesaplanmaz, işaretlenmemiş vakitler kazaya dönmez; dini hüküm gerektiren her şey Açık sorular'da, karar #39 ilmi incelemesine bırakılır.
- Ayrı store anahtarı: takip verisi ayarlardan bağımsız silinebilir.

## Riskler
- Gün sınırı: Yatsı gece yarısından sonra kılınırsa hangi güne işaretlenir? Varsayılan: işaret anındaki takvim günü değil, kullanıcının dokunduğu satırın günü (ana ekran o günün listesini gösterdiği sürece). Açık soru 3 ile birlikte netleşir.
- Ana ekran satırına ikinci bir dokunma hedefi eklemek mevcut satır eylemleriyle çakışabilir; görsel taslakta çözülür.
- `HuzurKit` public API değişir → App ve Widgets derlemesi doğrulanır.
