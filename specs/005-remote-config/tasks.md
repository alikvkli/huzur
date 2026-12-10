# Görevler: 005 — Remote config ve anonim metrik istemcisi

Kural: `[T]` = önce test yazılır. `[P]` = paralel yapılabilir. Bağımlı dış iş: `alikvkli/huzur-admin-api` yayın hattı (manifest + imzalı paketler).

## Faz A — Güven çekirdeği (HuzurKit)
- [x] RC-T01 [T] `CanonicalJSON` (RFC 8785) + test vektörleri — RC-FR-005, RC-AC-2
- [x] RC-T02 [T] `SignatureVerifier` (Ed25519, ≤ 2 anahtar, `keyId`, dolgulu base64 `signature`) + `Manifest` şeması — RC-FR-005…007, RC-FR-073, RC-AC-1, RC-AC-15
- [x] RC-T03 [T] `AppVersion` semver karşılaştırma — RC-FR-009, RC-AC-4

## Faz B — İstemci ve önbellek (HuzurKit)
- [x] RC-T04 [T] `StubURLProtocol` test altyapısı + `TestKeys` — RC-NFR-006
- [x] RC-T05 [T] `RemoteCache` (App Group, atomik yazım, okumada SHA) — RC-FR-020…022, RC-AC-6
- [x] RC-T06 [T] `RemoteConfigClient` (ETag/304, zaman aşımı, SHA küçük harf hex, minAppVersion, geri yürütme koruması, tur tekilleştirme) + `RemoteValues` — RC-FR-001…004, 008…012, 023, 062, 063, RC-AC-3…6, RC-AC-12, RC-AC-14

## Faz C — Paketler ve birleştiriciler [P]
- [x] RC-T10 [T] `ConfigBundle` + bayraklar + `minSupportedAppVersion` — RC-FR-030, 031
- [x] RC-T11 [T] `ContentBundle` + `ContentRepository(bundle:)` (`reviewed` süzmesi) — RC-FR-013, 032, RC-AC-8
- [x] RC-T12 [T] `RamadanBundle` + onaylı takvim kayıtları (#33'e bağlı; `YYYY-MM-DD`) — RC-FR-033, RC-FR-073, RC-AC-9, RC-AC-15
- [x] RC-T13 [T] `CopyBundle` + `RamadanCopy` onay kapısı (#33'e bağlı) — RC-FR-034, RC-AC-9
- [x] RC-T14 [T] `AnnouncementsBundle` + `AnnouncementPicker` (RFC 3339 UTC `Z`) — RC-FR-035, RC-FR-073
- [x] RC-T15 [T] `CitiesBundle` + `CityOverrides` aralık doğrulaması — RC-FR-036, RC-AC-10

## Faz D — Metrik [P]
- [x] RC-T20 [T] `MetricsCounter` izin listesi + `MetricsStore` (yerel gün `YYYY-MM-DD`, kırpma, yerel 7 gün penceresi) — RC-FR-050, 051, 053, 073
- [x] RC-T21 [T] `MetricsClient.flushIfDue` (günde 1, ayar kapalı, `flags.metrics`, Düşük Veri) — RC-FR-052…056, RC-AC-11

## Faz E — App entegrasyonu
- [x] RC-T30 `Info.plist`/xcconfig anahtarları (`HuzurRemoteBaseURL`, `API_BASE_URL`; değer yok) + `RemoteSync` (ön plan, 6 sa eşiği, geri çekilme) — RC-FR-001, 060, 064
- [x] RC-T31 `BackgroundRefresh`: plan önce, uzak tur sonra, iptal — RC-FR-060, 061
- [x] RC-T32 `AppModel` `RemoteValues` yayını, widget yenileme, şehir düzeltmesinde yeniden plan; widget salt okuma — RC-FR-025, 036, RC-NFR-003
- [x] RC-T33 Bayrak bağlama (kıble, Live Activity, Ramazan) + `UpdateNoteRow` + `AnnouncementRow` — RC-FR-030, 031, 035
- [x] RC-T34 Ayarlar "Anonim kullanım istatistiği" anahtarı + açıklama + sayaç listesi — RC-FR-054, 071
- [x] RC-T35 Sayaç noktaları (`app_open`, `notif_permission_on`, `ramadan_mode_on`, `widget_installed`, `qibla_open`) — RC-FR-050, 051

Faz E notları (#58):
- Eşik/geri çekilme ve boş taban adres davranışı HuzurKit'te (`RemoteSyncSchedule`, `RemoteSync`) ve `swift test` ile test edilir; App yalnızca bağlar (`AppRemote`).
- Taban adresler `Config/Remote.xcconfig`'te boştur; gerçek değer git'e girmeyen `Config/Remote.local.xcconfig`'ten gelir.
- "Anonim kullanım istatistiği" anahtarı Açık soru 1 kapanana kadar varsayılan **kapalı**dır; sayım ve gönderim için uzak `flags.metrics` açık olmalıdır.
- Bu sürümden önce listeden seçilmiş şehir kaydına, ad ve koordinat listedekiyle birebir aynıysa plaka kodu eklenir.

## Faz F — Gizlilik ve doğrulama
- [x] RC-T40 Gizlilik politikası metni ve App Privacy etiketi ("Data Not Linked to You" → Usage Data / Product Interaction) — RC-FR-070 — #26 ile birlikte — metin: `docs/privacy/gizlilik-politikasi.md`, etiket: `docs/privacy/app-privacy-etiketi.md`, `PrivacyInfo.xcprivacy` (App + Widgets); App Store Connect girişi #26
- [x] RC-T41 Bağımlılık taraması: `PrayerTimes/` ve `Notifications/` → `Remote/` import yok; `URLSession` yalnızca iki istemcide; yeni SDK yok — RC-FR-024, 072, RC-AC-7, RC-AC-13
- [ ] RC-T42 `swift test` + `xcodebuild` (App + Widgets) + staging yayınına karşı uçtan uca manuel tur (imzalı manifest, çevrimdışı, Düşük Veri) — RC-AC-13

## İlk indirme (#124)
- [x] RC-T43 Geçerli imzalı önbellekle çevrimdışı açılış, önbellek yoksa ilk indirme ve bağlantı bekleme ekranı (RC-FR-020…024).
- [x] RC-T44 İlk indirme ve yenilemelerde Düşük Güç ve Düşük Veri desteği, boş önbellekle widget ve Live Activity yer tutucuları (RC-FR-062, RC-NFR-003).
