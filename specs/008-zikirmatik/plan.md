# Plan 008: Zikirmatik

## Mimari

### HuzurKit (SwiftUI'den bağımsız, `swift test` ile test edilir)
- **Uzak bayrak** (`Remote/Bundles/ConfigBundle.swift`): `FeatureFlags.dhikr` ve `FlagOverrides.dhikr: Bool?`; `EffectiveRemoteConfig.fallbackFlags` içinde `true` (ZK-FR-042). Sözleşme: `docs/platform/contract.md` §3.2.
- **`Dhikr/Dhikr.swift`** (yeni modül klasörü `Packages/HuzurKit/Sources/HuzurKit/Dhikr/`)
  - `struct Dhikr: Codable, Sendable, Hashable, Identifiable { id: UUID; name: String; target: Int?; count: Int; rounds: Int; builtInKey: String? }`
  - `mutating func increment() -> DhikrEvent` (`.counted` / `.targetReached`), `decrement()`, `reset()`. Hedefte sayım 0'a döner, `rounds` 1 artar, `.targetReached` döner; tek yerde (ZK-FR-024).
  - Ad doğrulaması (boş değil, ≤ 40), hedef 1…9999 (ZK-FR-021).
- **`Dhikr/DhikrStore.swift`**
  - `struct DhikrState: Codable { items: [Dhikr]; selectedID: UUID?; hapticsEnabled: Bool = true }` — eksik anahtarlar varsayılan alır (geri uyum).
  - `struct DhikrStore` — `SettingsStore` deseniyle (`Settings/UserSettings.swift:149`) App Group `UserDefaults(suiteName: SettingsStore.appGroup)` üzerinde ayrı anahtar (`dhikr.state.v1`). `UserSettings`'e eklenmez: sayım sık yazılır, ayarlarla aynı kaydı kirletmez.
  - `load()`, `save(_:)`, `mutate(_ body: (inout DhikrState) -> Void)`; widget ve uygulama aynı fonksiyonu kullanır.
- **`Dhikr/DhikrCatalog.swift`** + **`Resources/dhikr_tr.json`**: `[{ "key": "subhanallah", "name": "…", "target": 33, "source": "…", "reviewed": false }]`. Yükleyici yalnızca `reviewed: true` kayıtları döner (ZK-FR-020, AC-5); `ContentRepository` yükleme deseni örnek alınır. İlk açılışta katalogdan başlangıç listesi kurulur; "Varsayılanları geri yükle" eksik `builtInKey`'leri ekler.

### Shared (App + Widgets ortak)
- **`Shared/DhikrIntents.swift`**: `struct IncrementDhikrIntent: AppIntent` — `DhikrStore.mutate { increment }`, ardından `WidgetCenter.shared.reloadTimelines(ofKind: "DhikrWidget")`. Projede henüz App Intent yok; `project.yml`'de `Shared` her iki hedefe dahil olduğundan ek ayar gerekmez (doğrulanır). iOS 18 hedefi `Button(intent:)` için yeterli.

### App
- `App/Sources/Views/Dhikr/DhikrCounterView.swift`: tam ekran dokunma alanı, `.sensoryFeedback(.impact(weight: .light), trigger: count)` ve hedefte `.sensoryFeedback(.success, …)` — mevcut desen: `Views/Qibla/QiblaView.swift:75`, `OnboardingView.swift:42`. `hapticsEnabled` false ise feedback verilmez. `onAppear/onDisappear` ile `UIApplication.shared.isIdleTimerDisabled` (ZK-FR-005). VoiceOver için `accessibilityAction` + `AccessibilityNotification.Announcement` (ZK-NFR-002).
- `App/Sources/Views/Dhikr/DhikrListView.swift`, `DhikrEditView.swift`: liste, ekle/düzenle/sil/sırala.
- `AppModel` (`App/Sources/AppModel.swift`): `dhikr: DhikrState` ve `DhikrStore`; değişiklikte kaydet + widget yenile. `scenePhase == .active` olunca store'dan yeniden yükle (widget artışlarını görmek için, ZK-FR-032).
- `HomeView` (`App/Sources/Views/HomeView.swift`): Kıble sayfası gibi (`HomeView.swift:89` `.sheet`) bir giriş; yer görsel taslakla kesinleşir (Açık soru 4).
- `Views/Settings/DhikrSettingsView.swift` + `SettingsView.swift` kök listeye "Zikirmatik" satırı (ZK-FR-041).
- Metinler: `App` String Catalog.

### Widgets
- `Widgets/Sources/DhikrWidget.swift`: `StaticConfiguration`, `TimelineProvider` tek giriş (değişiklik `reloadTimelines` ile gelir). Görünüm `Button(intent: IncrementDhikrIntent())`. Aileler ZK-FR-030.
- `Widgets/Sources/HuzurWidgets.swift`: bundle'a `DhikrWidget()` eklenir.
- Biçimleme yardımcıları `WidgetFormatting.swift`'ten yeniden kullanılır.

## Kararlar
- Ayrı store anahtarı (`UserSettings` değil): sık yazma, şema bağımsızlığı.
- Gömülü katalog `reviewed` kapısından geçer; onaysızsa kullanıcı listesi boş başlar ve yalnızca "Yeni zikir" görünür.

## Riskler
- App/widget eşzamanlı yazma: her iki taraf `load → mutate → save` yapar; kısa pencere içinde çakışma olası. Artış idempotent değildir ama tek kullanıcı, düşük frekans; kabul edilir. Test: art arda `mutate` çağrılarında sayım kaybı olmadığı.
- Widget yenileme bütçesi: etkileşimli widget kendi intent'inden sonra yeniden çizilir; uygulamadan gelen yenilemeler sayaç ekranından çıkışta toplu yapılır (her dokunuşta değil).
- `HuzurKit` public API değişir → App ve Widgets derlemesi doğrulanır.
