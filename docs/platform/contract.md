# Huzur Platform Sözleşmesi (v1.2)

Bu belge iOS uygulaması (`huzur`), admin API (`huzur-admin-api`) ve admin paneli (`huzur-admin-web`) arasındaki tek doğruluk kaynağıdır. Üç repodaki spec'ler buna referans verir; değişiklik önce burada yapılır (issue #51). Anayasa I/II'ye tabidir.

## 1. Bileşenler

| Bileşen | Teknoloji | Görev |
|---|---|---|
| `huzur-admin-api` | Java 21, Spring Boot 3, PostgreSQL (Flyway), Redis, S3 (MinIO) | Yönetim API'si, yayın (paket üretme + imzalama), anonim metrik toplama |
| `huzur-admin-web` | React 18, TypeScript, Vite, Ant Design 5 (+ ProComponents), TanStack Query | Tek yöneticili panel; nginx ile servis edilir |
| `huzur` (iOS) | HuzurKit `RemoteConfigClient`, `MetricsClient` (yalnızca URLSession) | Paket indirme, imza doğrulama, önbellek, ilk indirme; günlük sayaç gönderimi |
| Dağıtım | Docker, Dokploy | `api` ve `web` iki ayrı servis |

Gizli bilgiler (DB, Redis, S3, imza özel anahtarı, admin parolası) **yalnızca Dokploy ortam değişkenlerinde** durur; repoda, spec'te, örnek dosyada gerçek değer bulunmaz. Örnek dosyalar `.env.example` biçiminde yalnızca anahtar adlarını içerir.

## 2. Ortam değişkenleri (adlar)

`DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `REDIS_HOST`, `REDIS_PORT`, `SPRING_DATA_REDIS_PASSWORD`, `STORAGE_ENDPOINT`, `STORAGE_ACCESS_KEY`, `STORAGE_SECRET_KEY`, `STORAGE_PUBLIC_BUCKET` (= `huzur-public`), `STORAGE_PRIVATE_BUCKET` (= `huzur-private`), `PUBLIC_BASE_URL` (CDN/public bucket kökü), `SIGNING_PRIVATE_KEY` (Ed25519, PKCS#8 base64), `SIGNING_KEY_ID` (manifest `keyId`), `ADMIN_USERNAME`, `ADMIN_PASSWORD_HASH` (bcrypt), `JWT_SECRET`, `CORS_ALLOWED_ORIGINS`, `TRUSTED_PROXIES` (CIDR listesi; yalnızca bu adreslerden gelen `X-Forwarded-For` kabul edilir, §7.3).

## 3. Yayın paketleri (uygulamanın okuduğu tek şey)

Uygulama **API'ye değil**, `PUBLIC_BASE_URL` altındaki statik dosyalara gider. API yalnızca "yayınla" anında bu dosyaları üretir.

```
{PUBLIC_BASE_URL}/v1/manifest.json          # her yayında üzerine yazılır, Cache-Control: max-age=300
{PUBLIC_BASE_URL}/v1/bundles/{kind}/{version}.json   # değişmez, Cache-Control: immutable
{PUBLIC_BASE_URL}/v1/audio/{sha256}.m4a      # değişmez
```

`kind` ∈ `config`, `content`, `ramadan`, `copy`, `announcements`, `cities`.

### 3.1 Manifest

```json
{
  "schema": 1,
  "publishedAt": "2026-12-08T10:00:00Z",
  "bundles": {
    "config":  { "version": 12, "sha256": "…", "minAppVersion": "1.0.0" },
    "content": { "version": 4,  "sha256": "…", "minAppVersion": "1.0.0" }
  },
  "signature": "base64(Ed25519(canonicalJSON(manifest without signature)))",
  "keyId": "2026-01"
}
```

- Canonical JSON: anahtarlar alfabetik sıralı, boşluksuz, UTF-8 (RFC 8785 JCS). Ortak test vektörü: `docs/platform/test-vectors/manifest-v1.json`.
- Uygulama gömülü açık anahtar(lar)la `keyId` üzerinden doğrular. Anahtar rotasyonu için uygulamada en fazla 2 açık anahtar bulunur.
- Paket dosyasının SHA-256'sı manifest'teki değerle eşleşmezse paket reddedilir.
- `minAppVersion` uygulamanın sürümünden büyükse paket yok sayılır (o tür için varsa önceki geçerli önbellek kullanılır).

### 3.2 Paket içerikleri (özet şema)

- **config:** `{ "flags": { "ramadanMode": true, "liveActivity": true, "qibla": true, "dhikr": true, "metrics": true }, "minSupportedAppVersion": "1.0.0", "updateMessage": null | { "title", "body", "url" } }`
- **content:** `{ "items": [ { "id", "kind": "ayet"|"hadis", "text", "reference", "source", "reviewed": true, "reviewedAt" } ] }`. Yalnızca `reviewed: true` öğeler pakete girer.
- **ramadan:** `{ "years": [ { "hijriYear": 1448, "start": "2027-02-08", "end": "2027-03-09", "specialDays": [ { "date", "key": "kadir"|"arife"|"bayram" } ], "reviewed": true } ] }`
- **copy:** `{ "strings": { "<key>": { "tr": "…", "reviewed": true } } }`. Uygulamadaki onay kapısı (`RamadanCopy` vb.) yalnızca burada `reviewed: true` olan anahtarları açar.
- **announcements:** `{ "items": [ { "id", "text", "startsAt", "endsAt", "minAppVersion", "reviewed": true } ] }`
- **cities:** `{ "overrides": [ { "plateCode", "latitude", "longitude", "elevation" } ] }`

## 4. Anonim metrik

```
POST {API_BASE_URL}/public/v1/metrics
Content-Type: application/json
{ "day": "2026-12-08", "appVersion": "1.0.0", "osMajor": 18,
  "counters": { "app_open": 3, "notif_permission_on": 1, "ramadan_mode_on": 1, "widget_installed": 1, "qibla_open": 0 } }
→ 204
```

- Gönderim günde en fazla 1 kez, önceki günün sayaçları için. Kullanıcı Ayarlar'dan kapatabilir; `config.flags.metrics = false` iken hiç gönderilmez.
- Sayaç anahtarları sabit bir izin listesinden gelir (sunucu bilinmeyen anahtarı atar). Değerler 0–1000 aralığına kırpılır.
- Sunucu isteği yalnızca `(day, appVersion, osMajor, counter)` toplamına ekler; ham istek, IP, User-Agent saklanmaz ve loglanmaz. Kötüye kullanım için Redis tabanlı hız sınırı uygulanır; IP yalnızca bellekte, kısa ömürlü ve tuzlu hash olarak tutulur, kalıcı yazılmaz.

## 5. Admin API (özet)

- Kimlik doğrulama: tek yönetici. `POST /admin/v1/auth/login` (kullanıcı adı + parola) → kısa ömürlü JWT (HttpOnly cookie) + yenileme. Hız sınırı ve kilitleme.
- Kaynaklar (CRUD + taslak/onaylı durum): `/admin/v1/flags`, `/content-items`, `/ramadan-years`, `/copy-strings`, `/announcements`, `/city-overrides`, `/audio-assets`.
- Yayın: `GET /admin/v1/releases/status` (yayın öncesi durum), `POST /admin/v1/releases` (onaylı içerikten paketleri üret, imzala, S3'e yaz, manifest'i güncelle), `GET /admin/v1/releases` (son yayınlar listesi). Geri alma ve yayın farkı yoktur (karar 2026-12-08, kullanıcı; §7.2).
- Metrik raporu: `GET /admin/v1/metrics?from&to&groupBy=day|appVersion|osMajor`.
- Denetim kaydı tutulmaz (karar 2026-12-08, kullanıcı: panele tek yönetici girer). Ne zaman ne yayınlandığı `releases` kaydında, onaylar ilgili kaydın `reviewedAt`/`reviewNote` alanlarında görülür. Güvenlik olayları (`login_failed`, `locked`, `refresh_reuse`) yalnızca uygulama loguna, kişisel veri içermeden yazılır.
- OpenAPI: `/v3/api-docs`; web istemcisi bu şemadan tip üretir.
- `reviewed` alanı yalnızca açık bir "Onayla" eylemiyle `true` olur; onaylayan ve tarih kaydedilir. Dini içerikte onay tek yönetici tarafından verilir (karar 2026-12-08); ilmi inceleme kaydı `reviewNote` alanında tutulur.

## 6. Sürümleme

Sözleşme `v1` (son netleştirme v1.1, §7). Kırıcı değişiklik `v2` yoluyla yapılır; uygulama en az bir önceki şemayı okuyabilmelidir.

## 7. v1.1 netleştirmeleri (2026-12-08)

Üç spec'in (api, web, iOS 005) çıkardığı belirsizlikler burada karara bağlandı. Bu bölüm §1–§6 ile çelişirse bu bölüm geçerlidir.

### 7.1 Kodlama ve biçimler
- `sha256`: dosya baytlarının SHA-256'sı, **küçük harf hex** (64 karakter).
- `signature`: Ed25519 imzası, **standart base64 (dolgulu, RFC 4648 §4)**.
- Takvim tarihleri (`start`, `end`, `date`, metrik `day`): `YYYY-MM-DD`; anlamı Türkiye yerel takvim günüdür.
- `ramadan.years[].start` Ramazan'ın ilk günüdür; `end` **Ramazan Bayramı'nın ilk günüdür** (Ramazan'a dahil değil; son oruç günü `end − 1`). Bu yüzden `end − start` 29 ya da 30 gündür ve `bayram` özel günü `end` ile aynı gündür (karar 2026-12-08). Panelde alan adı "Bayramın ilk günü" olarak gösterilir. Zaman damgaları (`publishedAt`, `startsAt`, `endsAt`, `reviewedAt`): RFC 3339, UTC, `Z` ekli.
- `API_BASE_URL` sunucu ortam değişkeni değildir; iOS'ta xcconfig/Info.plist anahtarıdır. Sunucunun kendi dış adresini bilmesi gerekmez.

### 7.2 Yayın ve sürüm
- Yayın tek düğmedir: `POST /admin/v1/releases` gövdesizdir; **tüm** kind'lar için onaylı içerikten paket üretir. Kanonik baytları son yayınlanan paketle aynı olan kind'ın sürümü artmaz, dosyası yeniden yazılmaz. Hiçbir kind değişmemişse yanıt `409 nothing-to-publish` olur ve manifest değişmez.
- Her kind'ın `version` değeri tek yönlü artar. Uygulama, önbelleğindekinden **düşük** sürümlü bir paketi reddeder (geri yürütme koruması).
- Yazım sırası: önce paketler (`putIfAbsent`, değişmez), en son manifest. Herhangi bir yazım hata verirse manifest değişmez. Eş zamanlı yayın veritabanı kilidiyle engellenir.
- Yayın öncesi durum: `GET /admin/v1/releases/status` → kind başına pakete girecek öğe sayısı, onay bekleyen (girmeyecek) taslak sayısı, son yayından bu yana değişiklik olup olmadığı (`hasChanges`) ve son yayın zamanı.
- **Geri alma, yayın farkı ve yayın arşivi yoktur** (karar 2026-12-08, kullanıcı: panelde gereksiz). Bir hatayı düzeltmek için içerik panelde düzeltilip yeniden yayınlanır; bu yeni sürüm numarası alır.
- Anahtar rotasyonu: sunucuda aynı anda tek imza anahtarı vardır (`SIGNING_PRIVATE_KEY` + `SIGNING_KEY_ID`). Rotasyon: (1) yeni açık anahtar uygulamaya gömülüp mağazaya çıkar, (2) yeterli benimsemeden sonra Dokploy'da iki değişken değiştirilir, (3) eski açık anahtar sonraki uygulama sürümünde kaldırılır.

### 7.3 Kimlik doğrulama ve oturum
- İki adımlı doğrulama (TOTP) yoktur (karar 2026-12-08, kullanıcı). Giriş yalnızca kullanıcı adı + parola ile yapılır; koruma: bcrypt (maliyet ≥ 12), kilitleme ve hız sınırı. Parola uzunluğu için asgari sınır yoktur (karar 2026-12-08, kullanıcı).
- Erişim JWT'si 15 dk (`HZ_ACCESS` cookie, `Path=/admin/v1`), yenileme token'ı 7 gün (`HZ_REFRESH` cookie, `Path=/admin/v1/auth`). İkisi de `HttpOnly; Secure; SameSite=Strict`. Yenileme token'ı her kullanımda döner; veritabanında yalnızca hash'i tutulur; çıkışta ve parola değişiminde iptal edilir.
- Uçlar: `POST /admin/v1/auth/login`, `POST /admin/v1/auth/refresh`, `POST /admin/v1/auth/logout`, `GET /admin/v1/auth/me`.
- CSRF: double-submit; cookie `XSRF-TOKEN` (HttpOnly değil), başlık `X-XSRF-TOKEN` (Spring Security varsayılanı). Tüm değiştiren isteklerde zorunlu.
- Dağıtım: panel ve API **aynı kayıtlı alan adının** alt alan adlarındadır (örn. `admin.<alan>` ve `api.<alan>`), böylece `SameSite=Strict` çalışır. `CORS_ALLOWED_ORIGINS` yalnızca panel kökenini içerir, `allowCredentials=true`.
- Başarısız girişte kilitleme: 5 hatada 15 dk; kilit `(kullanıcı adı, ipHash)` çiftine bağlıdır, böylece başka bir adresten saldırı yöneticiyi dışarıda bırakamaz. `ipHash` = günlük rastgele tuzla HMAC (tuz Redis'te, 24 saat TTL); ham IP hiçbir yere yazılmaz (Anayasa I). İstemci IP'si yalnızca güvenilen ters vekilin (Traefik) `X-Forwarded-For` başlığından alınır. Ek olarak tüm girişler için genel bir hız sınırı (token bucket) vardır. Redis anahtarlarında ham kullanıcı adı yerine `HMAC(sunucu sırrı, kullanıcı adı)` kullanılır. Acil durumda kilit, Redis'teki `login:lock:*` anahtarları silinerek kaldırılır.
- CSRF token'ı panel tarafından cookie'den okunamaz (API ayrı host'tadır). Bu yüzden `GET /admin/v1/auth/csrf` → `{ "headerName": "X-XSRF-TOKEN", "token": "…" }` döner; panel bu değeri başlığa koyar, sunucu cookie ile karşılaştırır. `Domain` özniteliği kullanılmaz.
- Yenileme token'ları bir aileye bağlıdır. İptal edilmiş bir token tekrar gelirse ailedeki bütün token'lar iptal edilir ve uygulama loguna `refresh_reuse` uyarısı yazılır. Oturumun mutlak ömrü 30 gündür. Her token kimlik bilgisi parmak izi (`HMAC(JWT_SECRET, ADMIN_PASSWORD_HASH)`) taşır; parola değişince eski token'lar geçersiz olur.
- Kabul edilen riskler: hesap yalnızca parolayla korunur (TOTP yok); çıkıştan sonra erişim JWT'si en çok 15 dk daha geçerlidir.
- Prod'da `/v3/api-docs` kapalıdır; panel tipleri repodaki OpenAPI anlık görüntüsünden üretilir.

### 7.4 Kaynaklar, onay ve okuma uçları
- Onay: `POST /admin/v1/{kaynak}/{id}/approve` gövde `{ "reviewNote": "…" }` → `reviewed=true`, `reviewedAt`, `reviewedBy`. Onaylı bir öğenin pakete giren herhangi bir alanı değişirse `reviewed=false`'a döner ve yeniden onay ister; yalnızca `reviewNote` değişikliği onayı bozmaz. Onay geri çekme: `POST …/{id}/unapprove`.
- Onay akışı `content-items`, `ramadan-years`, `copy-strings`, `announcements` için geçerlidir. `flags` ve `city-overrides` dini içerik değildir; onaysızdır ve yayınla birlikte canlıya çıkar.
- Gösterge paneli yoktur (karar 2026-12-09, kullanıcı: tek yönetici için gereksiz). Metrikler `GET /admin/v1/metrics` raporundan, yayın durumu Yayınla sayfasından izlenir.
- Sayfalama: `?page=0&size=20` (en fazla 100) → `{ "content": [...], "page", "size", "totalElements" }`.
- Hatalar: RFC 9457 `application/problem+json`; `type` değerleri `…/problems/<kod>` (örn. `validation`, `invalid-credentials`, `locked`, `conflict`, `not-found`).

### 7.5 Ses dosyaları ve depolama
- `audio-assets`: `POST /admin/v1/audio-assets` multipart; ses `audio/mp4` (m4a) en fazla 5 MB → public bucket `v1/audio/{sha256}.m4a`; lisans belgesi (PDF, en fazla 10 MB) zorunlu → private bucket.
- v1'de ses dosyaları hiçbir pakete bağlı değildir (iOS tarafı sonraki faz). Bağlama v1.2'de `config.audio` alanıyla eklenecek.
- `STORAGE_PRIVATE_BUCKET` (`huzur-private`): yalnızca lisans belgeleri. Yayın arşivi tutulmaz (§7.2). Uygulama buraya hiç erişmez.

### 7.6 Metrik
- `day` kabul penceresi: sunucunun UTC tarihine göre `[bugün-8, bugün+1]` (cihaz yerel günü UTC'nin önünde olabilir); dışı `204` ile sessizce atılır.
- Hız sınırı Redis'tedir, dolayısıyla birden çok API örneğinde tutarlıdır. IP, Redis'te günlük rastgele tuzla (Redis'te, 24 saat TTL, kalıcı yazılmaz) hash'lenir; anahtar TTL'i 24 saattir.
- `metrics_daily`, sayaç toplamlarının yanında `(day, appVersion, osMajor)` başına `reports` (gönderim sayısı) tutar.
- Rapor alt eşiği: `reports < 10` olan gruplar raporda ayrı gösterilmez, "diğer" altında birleştirilir.

### 7.7 Dağıtım adresleri ve adlandırma (2026-12-08, revize)

Platform alan adı `cloudkit.com.tr` (Cloudflare DNS, yalnızca DNS — proxy kapalı; `*.cloudkit.com.tr` wildcard kaydı Dokploy sunucusuna). Sertifikalar Dokploy/Traefik üzerinden Let's Encrypt ile host başına alınır. Aynı alan adında başka projeler de çalışır.

**Adlandırma kuralı:** `<rol>.<proje>.cloudkit.com.tr`
- `<proje>`: kısa, küçük harf proje adı (`huzur`).
- `<rol>`: `app` (son kullanıcı web), `admin` (yönetim paneli), `api` (HTTP API), `cdn` (statik/salt okunur dosyalar), `docs` (dokümantasyon), `status` (durum sayfası).
- Ortam eki role eklenir, proje adına değil: `api-staging.huzur.cloudkit.com.tr`. Üretim eksizdir.
- Platform ortak servisleri proje seviyesi almaz: `dokploy.cloudkit.com.tr` (yönetim), `s3.cloudkit.com.tr` (nesne depolama API'si, gerekirse).
- Veritabanı, Redis gibi iç servisler hiçbir zaman alt alan adı almaz; yalnızca Docker ağı içinden erişilir.

| Adres | Servis | Not |
|---|---|---|
| `https://admin.huzur.cloudkit.com.tr` | `huzur-admin-web` (nginx) | `CORS_ALLOWED_ORIGINS` yalnızca bu köken |
| `https://api.huzur.cloudkit.com.tr` | `huzur-admin-api` | iOS `API_BASE_URL`; web `VITE_API_BASE_URL` |
| `https://cdn.huzur.cloudkit.com.tr` | `huzur-public` bucket'ın salt okunur önü | `PUBLIC_BASE_URL`; yalnızca `GET`/`HEAD`, `v1/` öneki |
| `https://app.huzur.cloudkit.com.tr` | `site` (nginx, statik) | Gizlilik `/gizlilik/` (Privacy Policy URL), destek `/destek/` (Support URL); kaynak `site/` |

**Paylaşılan alan adı güvenliği:** `cloudkit.com.tr` altındaki tüm projeler tarayıcı açısından aynı sitedir. Bu yüzden `SameSite=Strict` başka projelerin alt alan adlarına karşı koruma sağlamaz ve bir alt alan adı `Domain=cloudkit.com.tr` cookie'si yazabilir (cookie tossing). Önlemler:
- Tüm cookie'ler `__Host-` önekiyle yazılır (`__Host-HZ_ACCESS`, `__Host-HZ_REFRESH`, `__Host-XSRF-TOKEN`): `Secure`, `Path=/`, `Domain` yok. Bu, §7.3'teki adları ve path'leri geçersiz kılar; yenileme token'ının kapsamı path yerine sunucu tarafında yalnızca `/admin/v1/auth/refresh` ve `/logout` uçlarında okunarak sınırlandırılır.
- CSRF token'ı her zaman `GET /admin/v1/auth/csrf` gövdesinden alınır ve başlıkla gönderilir (§7.3).
- CORS köken listesi tam eşleşmedir; joker (`*.cloudkit.com.tr`) kullanılmaz.
- Hiçbir proje `Domain=cloudkit.com.tr` cookie'si yazmaz (tüm projeler için platform kuralı).

## 8. v1.2 — Panel v2 ve backend'den yönetilen içerik (2026-12-09)
Ayrıntı: `specs/010-panel-v2/spec.md`. v1.1'den farklı olan kurallar burada. Çelişki olursa §8 geçerlidir.

### 8.1 Kaydet = yayında
- Yöneticinin kaydı inceleme sayılır. Kaydedilen öğe `reviewed: true` olur. Anayasa III'ün künye şartı zorunlu alandır, künyesi olmayan kayıt reddedilir (`422`).
- API her kayıttan sonra yaklaşık 5 sn içinde kendisi yayın yapar. Ard arda gelen kayıtlar tek yayında birleşir ve aynı anda yalnızca bir yayın çalışır. `GET /admin/v1/releases/status` → `{ state: idle|publishing|failed, lastPublishedAt, error? }`.
- Onay uçları (`approve`/`unapprove`) geriye uyum için kalabilir. Panel bunları kullanmaz.

### 8.2 Yeni ve değişen paketler
| Tür | Şema |
|---|---|
| `dhikr` (yeni) | `{ items: [{ key, name, target (0 = hedefsiz, ≤9999), source, sortOrder }] }` |
| `calc` (yeni) | `{ methods: [{ id, name, fajrAngle, ishaAngle?, ishaInterval?, temkin: {imsak,gunes,ogle,ikindi,aksam,yatsi} }], kerahat: { afterSunrise, beforeNoon, beforeSunset }, defaults: { method, asr, verseTime, hadithTime }, reminderOptions: [int], sahurReminderOptions: [int] }`. Aralıklar: açı 10–20°, temkin −10…+10 dk, kerahat 0–60 dk. |
| `content` | Öğeye opsiyonel `date` (`YYYY-MM-DD`) eklenir. Aynı tarihe tek öğe sabitlenebilir. `kind` artık `dua` değerini de alabilir. |
| `cities` | `items: [{ plateCode, name, latitude, longitude, elevation, featured }]` (81 il). `overrides` kaldırılır. |
| `copy` | Uygulama ve widget'taki tüm String Catalog anahtarları: `strings[key] = { tr, group }`. Boş `tr` olursa uygulama katalogdaki metni kullanır. |
| `config` | `flags` alanına `tracking`, `kerahat`, `dailyContent`, `favorites`, `widgets`, `announcements`, `dhikr` eklenir. |

İstemci tanımadığı türü yok sayar. Doğrulanamayan paket olursa son geçerli paketi kullanır.

### 8.3 Tohum verisi ve ilk indirme
- `docs/platform/seed/*.json` uygulamanın bugünkü verisidir. API tablo boşsa bu veriyi yükler.
- iOS geçerli önbelleği kullanır. Önbellek hazır değilse imzalı manifest ve paketler indirilir. Ağ yoksa uygulama bağlantının dönmesini bekler.

### 8.4 Ses
§7.5'teki lisans belgesi şartı kaldırılmıştır. Ses kaydı yalnızca dosya (m4a, en fazla 5 MB) ve addan oluşur.

### 8.5 Ezan sesi panelden (2026-12-09)
- Panelde "Ezan Sesleri" listesinde en fazla bir ses "Uygulamada" olarak işaretlenir. İşaret değişince otomatik yayın yapılır (§8.1).
- Yükleme kuralı: m4a, en fazla 5 MB ve **en fazla 30 sn**. Süre MP4 `mvhd` başlığından okunur. 30 sn'yi aşan dosya `422` ile reddedilir ("Ses 30 saniyeden uzun. Kısaltıp yeniden yükleyin.").
- `config` paketi: `audio: { adhan: { path: "v1/audio/<sha256>.m4a", sha256, durationMs } | null }`. `null` olursa uygulama gömülü varsayılanı (`adhan_short.caf`) kullanır.
- iOS dosyayı `{PUBLIC_BASE_URL}/<path>` adresinden indirir ve sha256'yı doğrular. Sonra dosyayı `Library/Sounds/adhan-<sha256 ilk 12>.caf` olarak yerelde caf'e çevirir. Bildirimler bu adı kullanır. Dosya adında özet bulunduğu için eski bildirimler eski sesi korur. İndirme ya da çevirme başarısız olursa gömülü varsayılan kullanılır. Eski dosyalar bir sonraki planlamada silinir.
