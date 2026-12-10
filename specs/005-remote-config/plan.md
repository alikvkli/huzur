# Plan 005: Remote config ve anonim metrik istemcisi

## Mimari

**HuzurKit (`Sources/HuzurKit/Remote/`, saf Foundation + CryptoKit, `swift test` ile test edilir):**
- `CanonicalJSON` — RFC 8785 (JCS) kanonikleştirici. `JSONSerialization` ile çözülen ağacı yeniden yazar: anahtarlar UTF-16 kod birimi sırasıyla, boşluksuz, dizgiler JCS kaçış kurallarıyla, sayılar ECMAScript `Number.toString` biçiminde. `signature` alanını çıkaran `canonicalBytes(of:excluding:)` (RC-FR-005).
- `SignatureVerifier` — `[keyId: Curve25519.Signing.PublicKey]`, en fazla 2 giriş (init'te `precondition`). `verify(manifestData:) throws -> Manifest` (RC-FR-005…007). Üretim anahtarları `TrustedKeys.production` içinde yalnızca açık anahtar olarak; değerler bu spec'e yazılmaz, `huzur-admin-api` yayın hattından alınır.
- `Manifest`, `BundleEntry` (`version`, `sha256`, `minAppVersion`), `BundleKind` (`config`, `content`, `ramadan`, `copy`, `announcements`, `cities`, `dhikr`, `calc`; bilinmeyen → yok sayılır).
- `AppVersion` — semver karşılaştırma (eksik bileşen 0) (RC-FR-009).
- Paket modelleri (`Codable`, bilinmeyen alanları yok sayar): `ConfigBundle`, `ContentBundle`, `RamadanBundle`, `CopyBundle`, `AnnouncementsBundle`, `CitiesBundle`. Her biri `validated() -> Self?` ile alan doğrulaması ve `reviewed` süzmesi yapar (RC-FR-011, 013, 033, 036).
- `RemoteCache` — App Group kapsayıcısında `RemoteConfig/manifest.json`, `RemoteConfig/etag`, `RemoteConfig/index.json` (kabul edilmiş kind → sürüm/sha256, son denetim, uygulama sürümü, paketlerin imzalı manifest kanıtı), `RemoteConfig/bundles/{kind}-{version}.json`. Yazım sırası paketler → `index.json` → manifest; paket dosyası sürüm adı taşıdığından yeni paket `index.json` yerine konana kadar görünmez (yarım tur tutarsızlık bırakmaz). Atomik yazım, okumada imza ve SHA-256 tekrar kontrolü (RC-FR-020…022). Testte geçici dizin enjekte edilir. Saklı ETag yalnızca aynı uygulama sürümünde manifest ve uygun paketler geçerliyse gönderilir.
- `RemoteConfigClient` (actor) — `init(baseURL:session:cache:verifier:appVersion:)`. `refresh() async -> RefreshOutcome` Düşük Veri ve Düşük Güç modlarında da gerekli paketleri indirir. Tur tekilleştirme: süren `Task` saklanır (RC-FR-063). Zaman aşımları `URLRequest.timeoutInterval` + tur düzeyinde `withThrowingTaskGroup` iptali (RC-FR-004).
- `RemoteValues` (struct, `Sendable`) — tüm `kind`'lar için etkin değer; `RemoteValues.load(cache:appVersion:verifier:) -> RemoteValues` senkron ve ağsız (RC-FR-023, RC-NFR-001). Widget'lar yalnızca bunu kullanır.
- `ContentRepository`, `RamadanCalendar` ve `RemoteCopy` etkin paketleri kullanır. Paket örnekleri test hedeflerinin kaynaklarıdır.
- `MetricsCounter` enum (izin listesi), `MetricsStore` (App Group, gün → sayaç; 7 gün saklama, 0–1000 kırpma), `MetricsClient` (actor) — `record(_:)`, `setState(_:_:)`, `flushIfDue(now:enabled:flagEnabled:policy:)` (RC-FR-050…056).

Bağımlılık kuralı: `PrayerTimes/` ve `Notifications/` modülleri `Remote/`'u import etmez ve çağırmaz (RC-FR-024, RC-AC-7). Şehir düzeltmesi App tarafında `SavedLocation` güncellemesiyle planlayıcıya ulaşır.

**App:**
- `Info.plist` anahtarları `HuzurRemoteBaseURL` (manifest/paket kökü, CDN) ve `API_BASE_URL` (metrik tabanı; sözleşme §7.1, sunucu ortam değişkeni değildir) — değerler xcconfig'ten (`Config/Remote.xcconfig`, repoda yalnızca anahtar adı ve boş/yer tutucu; gerçek değer CI/yerel ortamdan). Host spec'e ya da koda yazılmaz.
- `Services/RemoteSync.swift` — `RemoteConfigClient` + `MetricsClient` örneklerini kurar; `scenePhase == .active` geçişinde 6 sa eşiği ve geri çekilme (RC-FR-060, 064); `ProcessInfo.isLowPowerModeEnabled` ve `NWPathMonitor.isConstrained` ile metrik gönderimini erteleme (RC-FR-062).
- `BackgroundRefresh.performHeadlessRefresh` — önce mevcut bildirim yeniden planı, sonra `RemoteSync.backgroundTurn()`; iptal edilebilir (RC-FR-060, 061).
- `AppModel` — geçerli önbellek yoksa ilk indirme ve bekleme ekranı. `NWPathMonitor` bağlantının dönmesini izler. Uygulamanın ön plana gelmesi yeniden denemeyi tetikler. Paketler doğrulandıktan sonra kurulum ekranı açılır.
- `AppModel` — `RemoteValues` yayını; değişince `WidgetCenter.reloadAllTimelines()`, şehir düzeltmesi seçili şehri etkiliyorsa yeniden plan (RC-FR-025, 036).
- Bayrak bağlama: `qibla` → `HomeView` kıble düğmesi; `liveActivity` → Live Activity başlatma; `ramadanMode` → spec 004 giriş noktası (RC-FR-030).
- `Views/Home/UpdateNoteRow.swift`, `Views/Home/AnnouncementRow.swift` — tek satır, kapatılabilir, spec 002 yazı/renk kuralları; kart/rozet yok (RC-FR-031, 035).
- `SettingsView` — "Anonim kullanım istatistiği" `Toggle` + açıklama + gönderilen anahtar listesi (RC-FR-054, 071).
- Sayaç noktaları: `app_open` (ön plana geliş, günde sayılır), `notif_permission_on` (izin durumu okunduğunda), `ramadan_mode_on`, `widget_installed` (`WidgetCenter.getCurrentConfigurations`), `qibla_open` (`QiblaView.onAppear`).

**Widgets:** `RemoteValues.load` ile salt okuma. Geçerli önbellek yoksa nötr yer tutucu gösterilir (RC-NFR-003).

## Test stratejisi
- `StubURLProtocol` — istek kaydı + programlanabilir yanıt (durum kodu, başlık, gövde, gecikme, `URLError`). `URLSessionConfiguration.ephemeral.protocolClasses = [StubURLProtocol.self]`. Swift Testing `.serialized` suite ile paylaşılan durum çakışmaz.
- `TestKeys` — testte `Curve25519.Signing.PrivateKey()` ile üretilir; test fikstürleri çalışma anında imzalanır, depoya özel anahtar girmez.
- Testler: kanonik JSON (RFC 8785 örnekleri), imza (geçerli/bozuk/bilinmeyen keyId/ikinci anahtar), SHA uyuşmazlığı, bozuk JSON, `minAppVersion`, ETag/304, geri yürütme koruması (RC-AC-14), biçim kuralları (RC-AC-15: küçük harf sha256, dolgulu base64, YYYY-MM-DD, RFC 3339 `Z`), önbellek atomikliği ve bozulma, çevrimdışı açılış, ilk indirme durumları ve bekleme ekranı, metrik bütçesi ve kapatma, Düşük Veri politikası, eşzamanlı tur tekilleştirme.

## Görev bölümü (orkestrasyon)
- **Faz A** (tek görev): `CanonicalJSON` + `SignatureVerifier` + `Manifest` + `AppVersion` (RC-T01…RC-T03).
- **Faz B** (A'dan sonra): `RemoteCache` + `RemoteConfigClient` + `RemoteValues` (RC-T04…RC-T06).
- **Faz C ∥ Faz D** (B'den sonra, ayrık dosyalar):
  - **C:** paket modelleri + birleştiriciler (`Remote/Bundles/*`, `Content/`, `Ramadan/` uzantıları) (RC-T10…RC-T15). `ramadan`/`copy` birleştiricileri spec 004'ün `RamadanCalendar` ve `RamadanCopy` türlerine bağlıdır (#33).
  - **D:** `MetricsClient` + `MetricsStore` (`Remote/Metrics/*`) (RC-T20…RC-T21).
- **Faz E:** App entegrasyonu — `RemoteSync`, `BackgroundRefresh`, bayraklar, ana ekran satırları, Ayarlar anahtarı, sayaç noktaları (RC-T30…RC-T35).
- **Faz F:** gizlilik metni/etiketi (#26), doğrulama, tarama (RC-T40…RC-T42).
- HuzurKit public API'si genişlediği için App ve Widgets derlemesi doğrulanır (CLAUDE.md).
