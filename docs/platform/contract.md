# Huzur Platform Sözleşmesi (v1.8)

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
{PUBLIC_BASE_URL}/v1/greetings/{sha256}.jpg|.mp4  # değişmez, Cache-Control: immutable (§9)
```

`kind` ∈ `config`, `content`, `ramadan`, `copy`, `announcements`, `cities`, `dhikr`, `calc` (§8.2), `greetings` (§9), `days` (§10), `quran` (§13).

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
{ "day": "2026-12-08", "appVersion": "1.0.0", "osMajor": 18, "platform": "ios",
  "counters": { "app_open": 3, "notif_permission_on": 1, "ramadan_mode_on": 1, "widget_installed": 1, "qibla_open": 0 } }
→ 204
```

- Gönderim Türkiye takvimine göre günde en fazla bir kez denenir. Yalnızca tamamlanmış günlerin sayaçları gönderilir. Ağ hatası, `429` veya `5xx` nedeniyle bekleyen gün, saklama süresi içinde sonraki güne kalır. Kullanıcı Ayarlar'dan kapatabilir; `config.flags.metrics = false` iken hiç gönderilmez.
- `platform` alanı isteğe bağlıdır; izin listesi `"ios" | "android"`. Alan gönderilmezse sunucu `"ios"` kabul eder (eski iOS sürümleriyle geriye dönük uyumluluk); izin listesi dışındaki değerler `400` ile reddedilir.
- Sayaç anahtarları sabit bir izin listesinden gelir (sunucu bilinmeyen anahtarı atar). Değerler 0–1000 aralığına kırpılır.
- Sunucu isteği yalnızca `(day, appVersion, osMajor, platform, counter)` toplamına ekler; ham istek, IP, User-Agent saklanmaz ve loglanmaz. Kötüye kullanım için Redis tabanlı hız sınırı uygulanır; IP yalnızca bellekte, kısa ömürlü ve tuzlu hash olarak tutulur, kalıcı yazılmaz.

### 4.1 Oturum kaydı (iOS ve Android, spec 018)

iOS ve Android uygulamaları, Session Replay SDK'sı ile `https://replay-collector.cloudkit.com.tr` adresine ekran kaydı gönderir. Kayıt varsayılan açıktır ve Ayarlar'dan kapatılır. Admin API bu veriyi almaz ve `config.flags.metrics` onu etkilemez. Kapsam ve maskeleme: `specs/018-oturum-kaydi/spec.md`.

Android 2026-12-27'de eklendi (proje sahibi kararı, huzur-android#56). İki uygulama aynı proje anahtarını ve ekran adlarını kullanır; panel platformu ayırır. Android'de kayıt Pil Tasarrufu ve Veri Tasarrufu açıkken durur, alt sayfalar ile iletişim kutuları kaydedilmez. Compose alanları SDK'da izlenmediği için form analizi yalnızca iOS'ta çalışır.

## 5. Admin API (özet)

- Kimlik doğrulama: tek yönetici. `POST /admin/v1/auth/login` (kullanıcı adı + parola) → kısa ömürlü JWT (HttpOnly cookie) + yenileme. Hız sınırı ve kilitleme.
- Kaynaklar (CRUD + taslak/onaylı durum): `/admin/v1/flags`, `/content-items`, `/ramadan-years`, `/copy-strings`, `/announcements`, `/city-overrides`, `/audio-assets`, `/greetings`, `/greeting-categories` (§9.4).
- Yayın: `GET /admin/v1/releases/status` (yayın öncesi durum), `POST /admin/v1/releases` (onaylı içerikten paketleri üret, imzala, S3'e yaz, manifest'i güncelle), `GET /admin/v1/releases` (son yayınlar listesi). Geri alma ve yayın farkı yoktur (karar 2026-12-08, kullanıcı; §7.2).
- Metrik raporu: `GET /admin/v1/metrics?from&to&groupBy=day|appVersion|osMajor[&platform=ios|android]`.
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
- Liste filtreleri (2026-12-11): panel listeyi tümüyle çekmez, ekrandaki sayfayı ister. Filtre sunucuda uygulanır, `totalElements` filtrelenmiş sayıdır.
  - `GET /admin/v1/content-items`: `kind` (`ayet`\|`hadis`\|`dua`, kayıttaki değerler), `q` (referans, metin ve kaynakta büyük/küçük harf ve Türkçe karakter duyarsız arama), `from`/`to` (`date` aralığı, uçlar dahil; takvim ve "Bu hafta" için). Sıralama mevcut sıradır.
  - `GET /admin/v1/greetings`: mevcut `category`, `type` filtreleri; panel sayfa sayfa ister.
- Hatalar: RFC 9457 `application/problem+json`; `type` değerleri `…/problems/<kod>` (örn. `validation`, `invalid-credentials`, `locked`, `conflict`, `not-found`).

### 7.5 Ses dosyaları ve depolama
- `audio-assets`: `POST /admin/v1/audio-assets` multipart; ses `audio/mp4` (m4a) en fazla 5 MB → public bucket `v1/audio/{sha256}.m4a`; lisans belgesi (PDF, en fazla 10 MB) zorunlu → private bucket.
- v1'de ses dosyaları hiçbir pakete bağlı değildir (iOS tarafı sonraki faz). Bağlama v1.2'de `config.audio` alanıyla eklenecek.
- `STORAGE_PRIVATE_BUCKET` (`huzur-private`): yalnızca lisans belgeleri. Yayın arşivi tutulmaz (§7.2). Uygulama buraya hiç erişmez.

### 7.6 Metrik
- `day` kabul penceresi: sunucunun UTC tarihine göre `[bugün-8, bugün+1]` (Türkiye yerel günü UTC'nin önünde olabilir); dışı `204` ile sessizce atılır.
- Hız sınırı Redis'tedir, dolayısıyla birden çok API örneğinde tutarlıdır. IP, Redis'te günlük rastgele tuzla (Redis'te, 24 saat TTL, kalıcı yazılmaz) hash'lenir; anahtar TTL'i 24 saattir.
- `metrics_daily`, her `(day, appVersion, osMajor, platform, counter)` satırında sayaç toplamını ve o sayacı içeren gönderim sayısını tutar (`platform` eksikse `"ios"` sayılır). Raporda isteğe bağlı `platform=ios|android` süzgeci uygulanır; gönderimler önce aynı `(day, appVersion, osMajor, platform)` içindeki sayaç sayılarının en büyüğüyle hesaplanır, ardından seçilen gruba göre toplanır. Tüm sayaçları taşıyan istemci istekleri bu yöntemle birer kez sayılır. Eksik sayaç taşıyan isteklerde geçmiş toplam yalnızca bir alt sınır olarak hesaplanabilir.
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
| `dhikr` (yeni) | `{ items: [{ key, name, target (0 = hedefsiz, ≤9999), source, sortOrder }] }`. `source` boş olabilir; istemci kaydı bu yüzden elemez. |
| `calc` (yeni) | `{ methods: [{ id, name, fajrAngle, ishaAngle?, ishaInterval?, temkin: {imsak,gunes,ogle,ikindi,aksam,yatsi} }], kerahat: { afterSunrise, beforeNoon, beforeSunset }, defaults: { method, asr, verseTime, hadithTime }, reminderOptions: [int], sahurReminderOptions: [int] }`. Aralıklar: açı 10–20°, temkin −10…+10 dk, kerahat 0–60 dk. `diyanet` yönteminde şehir ya da cihaz rakımı vakit hesabına katılmaz; diğer yöntemlerde gün doğumu/batımı ufkunu düzeltir. |
| `content` | Öğeye opsiyonel `date` (`YYYY-MM-DD`) eklenir. Aynı tarihe tek öğe sabitlenebilir. `kind` artık `dua` değerini de alabilir. |
| `cities` | `items: [{ plateCode, name, latitude, longitude, elevation, featured }]` (81 il). `overrides` kaldırılır. |
| `copy` | Uygulama ve widget'taki tüm String Catalog anahtarları: `strings[key] = { tr, group }`. Boş `tr` olursa uygulama katalogdaki metni kullanır. |
| `config` | `flags` alanına `tracking`, `kerahat`, `dailyContent`, `favorites`, `widgets`, `announcements`, `dhikr` eklenir. |

İstemci tanımadığı türü yok sayar. Doğrulanamayan paket olursa son geçerli paketi kullanır.

### 8.3 Tohum verisi ve ilk indirme
- `docs/platform/seed/*.json` uygulamanın bugünkü verisidir. API tablo boşsa bu veriyi yükler.
- Yeni `copy` anahtarları uygulama ve API tohumlarına aynı String Catalog anahtarıyla eklenir. Yer tutucular korunur (`%lld` tam sayı, `%@` metin). Dolu tablolarda yeni anahtarlar mevcut panel kayıtlarına dokunmadan eklenir.
- iOS geçerli önbelleği kullanır. Önbellek hazır değilse imzalı manifest ve paketler indirilir. Ağ yoksa uygulama bağlantının dönmesini bekler.

### 8.4 Ses
§7.5'teki lisans belgesi şartı kaldırılmıştır. Ses kaydı yalnızca dosya (m4a, en fazla 5 MB) ve addan oluşur.

### 8.5 Ezan sesi panelden (2026-12-09)
- Panelde "Ezan Sesleri" listesinde en fazla bir ses "Uygulamada" olarak işaretlenir. İşaret değişince otomatik yayın yapılır (§8.1).
- Yükleme kuralı: m4a, en fazla 5 MB ve **en fazla 30 sn**. Süre MP4 `mvhd` başlığından okunur. 30 sn'yi aşan dosya `422` ile reddedilir ("Ses 30 saniyeden uzun. Kısaltıp yeniden yükleyin.").
- `config` paketi: `audio: { adhan: { path: "v1/audio/<sha256>.m4a", sha256, durationMs } | null }`. `null` olursa uygulama gömülü varsayılanı (`adhan_short.caf`) kullanır.
- Etkin ezan sesi, gerekli `config` paketinin bir parçası olarak Düşük Veri ve Düşük Güç modlarında da indirilir. Cihazda aynı SHA-256 için geçerli bir dosya varsa yeniden indirilmez.
- iOS dosyayı `{PUBLIC_BASE_URL}/<path>` adresinden indirir ve sha256'yı doğrular. Sonra dosyayı `Library/Sounds/adhan-<sha256 ilk 12>.caf` olarak yerelde caf'e çevirir. Bildirimler bu adı kullanır. Dosya adında özet bulunduğu için eski bildirimler eski sesi korur. İndirme ya da çevirme başarısız olursa gömülü varsayılan kullanılır. Eski dosyalar bir sonraki planlamada silinir.

## 9. v1.3 — Tebrikler: `greetings` paketi (2026-12-10)
Ayrıntı: `specs/011-tebrikler/spec.md`. Kullanıcıya görünen ad **Tebrikler**'dir; teknik adlar (kind, adres, uç, bayrak) `greetings`'tir. Bir tebrik görsel ya da videodur. Değişiklik eklemelidir: `greetings` kind'ını tanımayan istemci yok sayar (§8.2).

### 9.1 Paket şeması

```json
{
  "categories": [ { "key": "cuma", "name": "Cuma", "sortOrder": 1 } ],
  "items": [
    {
      "id": "…", "type": "image", "category": "cuma",
      "width": 1080, "height": 1920, "color": "#2F4F45",
      "alt": "Hayırlı Cumalar. Dualarınız kabul olsun.",
      "date": "2026-12-11",
      "visibleFrom": "2026-12-10", "visibleUntil": "2026-12-12",
      "sortOrder": 0,
      "thumb": { "sha256": "…", "bytes": 41230 },
      "full":  { "sha256": "…", "bytes": 312004 }
    },
    {
      "id": "…", "type": "video", "category": "kandil",
      "width": 720, "height": 1280, "color": "#1F2A4D",
      "alt": "Mübarek Regaip Kandiliniz.",
      "sortOrder": 1,
      "durationMs": 14800,
      "poster": { "sha256": "…", "bytes": 52110 },
      "video":  { "sha256": "…", "bytes": 4620311 }
    }
  ]
}
```

Ortak alanlar:

| Alan | Kural |
|---|---|
| `categories[].key` | Küçük harf, `[a-z0-9-]`, ≤40, benzersiz, oluşturulduktan sonra değişmez. |
| `categories[].name` | Zorunlu, ≤40. `Tümü` ve `Favoriler` uygulamaya aittir, kategori adı olamaz. |
| `id` | Kalıcı ve benzersiz metin; favoriler bu değere bağlanır. Silinen `id` yeniden kullanılmaz. |
| `type` | `image` \| `video`. İstemci tanımadığı türdeki öğeyi atlar. |
| `category` | Paketteki bir `categories[].key`. |
| `width`, `height` | `full` ya da `video` dosyasının piksel boyutu. |
| `color` | `#RRGGBB`, baskın renk (videoda poster karesinden): yer tutucu ve kenar dolgusu. |
| `alt` | **Zorunlu**, boş olamaz, ≤200. VoiceOver bunu okur. |
| `date` | Opsiyonel `YYYY-MM-DD`: öğenin ait olduğu özel gün (§9.3). Görünürlüğü etkilemez. |
| `visibleFrom`, `visibleUntil` | Opsiyonel `YYYY-MM-DD`, iki uç dahil (§7.1). Yoksa o yönde sınır yoktur. `visibleFrom` ≤ `visibleUntil`. |
| `sortOrder` | Tam sayı ≥ 0. |

Türe bağlı alanlar (hepsi o tür için zorunlu; dosya alanları `{ sha256 (§7.1), bytes }`):

| `type` | Alan | Adres |
|---|---|---|
| `image` | `thumb`, `full` | `{PUBLIC_BASE_URL}/v1/greetings/{sha256}.jpg` |
| `video` | `poster` | `{PUBLIC_BASE_URL}/v1/greetings/{sha256}.jpg` |
| `video` | `video` | `{PUBLIC_BASE_URL}/v1/greetings/{sha256}.mp4` |
| `video` | `durationMs` | — (tam sayı, 1–60000) |

- Pakete yalnızca onaylı (`reviewed: true`) ve işlenmesi bitmiş öğeler girer. Yeni yüklenen öğe taslaktır; panelde alt metniyle kaydedilince onaylanır (§8.1). Üzerinde ayet ya da hadis yazan öğede künye görselin ya da videonun içinde yer alır (Anayasa III).
- `categories` bütün kategorileri taşır. Tohum: `cuma`, `kandil`, `bayram`, `ramazan` (bu sırayla). Kategori eklenip çıkarılabilir; uygulama menüsü paketten kurulur.

### 9.2 İstemci davranışı
- İndeks diğer paketlerle aynı yoldan doğrulanır (imzalı manifest, sha256, sürüm geri yürütme koruması).
- `greetings` **isteğe bağlı** pakettir: manifest'te yoksa ya da indirilemezse ilk açılış beklemez (§8.3'ün hazır olma şartına girmez).
- Filtre: bugün (Türkiye yerel takvim günü) görünürlük aralığında olanlar. Sıralama: `sortOrder` artan, sonra `date` yeniden eskiye (`date` olmayan sonda), sonra `id`.
- Sayfalama istemci tarafındadır: indeks 20'şer gösterilir, dosyalar tembel indirilir.
- Tamamı indirilen her dosyanın sha256'sı doğrulanır; eşleşmeyen dosya atılır ve kullanılmaz. Video, tamamı inmeden `{sha256}.mp4` adresinden akıtılarak oynatılabilir (TLS, kendi CDN'imiz); paylaşma, Fotoğraflar'a kaydetme ve önbellek yalnızca doğrulanmış tam dosyayla yapılır.
- Dosyalar cihazda sha256 adıyla, boyut sınırlı (LRU) önbellekte tutulur.
- İndeks 2000 öğeyi aşarsa sayfalı indekse geçilir (ayrı sözleşme değişikliği). O zamana kadar API en fazla 2000 öğe yayınlar.
- Favoriler yalnızca cihazdadır. Dosya isteklerinde kimlik, konum ya da cihaz bilgisi gönderilmez; paylaşım, indirme, izlenme ve favori sayısı sunucuya iletilmez (Anayasa I).

### 9.3 `config` bayrakları
`flags` alanına iki anahtar eklenir; eksikse ikisi de `false` sayılır (eski paketlerde ve içerik hazır olmadan Tebrikler gizli kalır).

| Bayrak | `false` iken |
|---|---|
| `greetings` | Tebrikler sekmesi ve girişleri gizlenir, dosya indirilmez. |
| `greetingSuggestions` | Ana sayfadaki özel gün önerisi satırı gizlenir. Bildirim hiçbir durumda gönderilmez. |

Öneri satırı: Cuma günü `cuma` kategorisinde görünür öğe varsa, ya da `date` değeri bugün olan görünür bir öğe varsa gösterilir ve o kategoriyi açar.

### 9.4 Admin uçları
Hepsi §5 ve §7.3 kimlik doğrulaması ve CSRF kuralına tabidir.

| Uç | İş |
|---|---|
| `POST /admin/v1/greetings` | `multipart/form-data`, bir ya da birden çok görsel veya video. Ortak alan: `categoryKey` (zorunlu). Öğeler taslak (`reviewed: false`) oluşur. |
| `POST /admin/v1/greetings/import-url` | Bağlantıdan içe aktarma (§9.7). JSON: `{ "url", "categoryKey" }`. Yanıt `POST /admin/v1/greetings` ile aynı (`created`, `rejected`). |
| `GET /admin/v1/greetings` | Sayfalı liste (§7.4), `category` ve `type` filtresi; dosya adresleri ve `processing: pending\|ready\|failed` (+ `processingError`) ile. |
| `GET /admin/v1/greetings/{id}` | Tek öğe, aynı alanlar. Bağlantıdan eklenen öğede `sourceUrl` de döner (yalnız panel; pakete girmez). |
| `PUT /admin/v1/greetings/{id}` | `categoryKey`, `alt`, `date`, `visibleFrom`, `visibleUntil`, `sortOrder`, `reviewed` (verilmezse `true`, §8.1). `reviewed: true` iken `alt` boşsa `422`. Paneldeki onay anahtarı `reviewed` alanıdır; `false` öğeyi paketten çıkarır. |
| `PUT /admin/v1/greetings/order` | `{ "ids": [ … ] }`: sıraya göre `sortOrder` yazar. |
| `DELETE /admin/v1/greetings/{id}` | Kaydı siler; dosyalar sonraki başarılı yayından sonra, başka kayıt kullanmıyorsa temizlenir. |
| `GET/POST/PUT/DELETE /admin/v1/greeting-categories` | Ad, anahtar, sıra. İçinde öğe olan kategori silinemez (`409 conflict`). |

### 9.5 Dosya sınırları ve işleme
Tür, dosya içeriğinden doğrulanır (uzantıya güvenilmez). İstek başına en fazla 20 dosya ve toplam 200 MB. Aşan ya da tanınmayan dosya Türkçe açıklamayla reddedilir, diğerleri yüklenir. Yanıt: `{ "created": [ … ], "rejected": [ { "filename", "reason" } ] }`; hiçbir dosya kabul edilmezse `422`. Orijinal dosya, işlem bitince silinir.

**Görsel**
- Kabul: JPEG, PNG, HEIC; en fazla 10 MB, kısa kenar en az 720 px, en fazla 50 megapiksel.
- **EXIF, konum, XMP ve diğer üstveri silinir.** EXIF yönü piksellere uygulanır.
- Çıktı: sRGB, saydamlık beyaza düzleştirilmiş JPEG. `full`: uzun kenar ≤1920 px, genişlik ≤1440 px; `thumb`: uzun kenar ≤640 px, genişlik ≤480 px. Küçük kaynak büyütülmez.

**Video**
- Kabul: MP4, MOV; en fazla 50 MB ve 60 sn.
- Sunucu `ffmpeg` ile dönüştürür: H.264 (yuv420p) + AAC MP4, 720×1280 kutusuna sığar (oran korunur, büyütülmez, çift sayı boyut), video en çok yaklaşık 2,5 Mbps, `+faststart`. Sessiz kaynak sessiz kalır.
- **Üstveri, konum, bölüm ve ek veri izleri silinir** (`-map_metadata -1`; yalnızca ilk video ve ses izi taşınır). Döndürme bilgisi piksellere uygulanır.
- Poster: videonun ilk anlamlı karesinden, video boyutunda JPEG.
- Dönüştürme arka planda yapılır: yükleme yanıtı beklemez, öğe `processing: pending` döner. `ready` olmayan öğe onaylanamaz ve pakete girmez.

`width`, `height`, `color`, `durationMs`, `sha256`, `bytes` sunucuda üretilir. Dosyalar `STORAGE_PUBLIC_BUCKET` → `v1/greetings/`, `Content-Type: image/jpeg` ya da `video/mp4`, `Cache-Control: immutable`.

### 9.6 Yayın
- `greetings`, yayının ürettiği kind'lara eklenir. Sürüm, kanonik bayt ve yazım sırası kuralları aynıdır (§7.2): önce dosyalar, sonra paket, en son manifest.
- Öğe ve kategori kaydı, sıralaması ve silinmesi §8.1 otomatik yayınını tetikler.

### 9.7 Bağlantıdan içe aktarma (2026-12-11)
`POST /admin/v1/greetings/import-url`, `url`'deki medyayı sunucuda indirir ve §9.5 işleme hattına sokar: aynı sınırlar, üstveri silme, poster, `sha256` tekilleştirme. Öğeler taslak oluşur, `sourceUrl` saklanır. İndirilen ara dosyalar işlem bitince silinir.

| Bağlantı türü | Yöntem |
|---|---|
| Doğrudan dosya (görsel/video) | Gövde indirilir; tür içerikten doğrulanır. İçe aktarmada görsel için WebP de kabul edilir (JPEG'e dönüştürülür). |
| Instagram (gönderi, reels), TikTok | `yt-dlp` ile en iyi kalite, filigransız; çoklu gönderide her öğe ayrı tebrik olur (en fazla 20). |
| Diğer HTML sayfası | `og:video`, yoksa `og:image` (ve `twitter:image`) indirilir. Bulunamazsa `422`. |

- **Güvenlik:** yalnız `http`/`https`. Ad çözümlendikten sonra döngü, özel, yerel, link-local ve çok noktaya yayın adresleri reddedilir; her yönlendirmede (en çok 5) yeniden denetlenir. Boyut sınırı akış sırasında uygulanır; zaman aşımı bağlantı için 10 sn, toplam 90 sn. Oturum açılmaz. Yalnız TikTok’un her ziyaretçiye verdiği geçici çerez, işlem boyunca bellekte ve yalnız `tiktok.com` için kullanılır; robot kontrolü çözülmez.
- **Hatalar:** `422` ile `rejected[].reason` sade Türkçe, ne olduğunu ve ne yapılacağını söyler (ör. "Bu gönderi gizli ya da silinmiş. Herkese açık bir gönderinin bağlantısını deneyin."). `filename` alanında bağlantı yer alır.
- `yt-dlp` sürümü imajda sabitlenir ve tek satırla güncellenir.

## 10. v1.4 — Dini günler: `days` paketi (2026-12-10)
Ayrıntı: `specs/014-dini-gunler/spec.md`. Değişiklik eklemelidir: `days` kind'ını tanımayan istemci onu yok sayar (§8.2).

### 10.1 Paket şeması
```json
{
  "items": [
    { "id": "…", "name": "Regaip Kandili", "type": "kandil", "date": "2026-12-10", "greetingCategory": "kandil" },
    { "id": "…", "name": "Kurban Bayramı", "type": "bayram", "date": "2027-05-16", "endDate": "2027-05-19", "greetingCategory": "bayram" }
  ]
}
```

| Alan | Kural |
|---|---|
| `id` | Kalıcı ve benzersiz metin. |
| `name` | Zorunlu, en fazla 60 karakter. Kullanıcıya olduğu gibi gösterilir. |
| `type` | `kandil` \| `bayram` \| `gun`. İstemci tanımadığı türü `gun` sayar. |
| `date` | `YYYY-MM-DD` (§7.1). Kandilde akşamı kandil gecesi olan gündür. |
| `endDate` | Opsiyonel `YYYY-MM-DD`, iki uç dahil. `date` ≤ `endDate` olmalı ve aralık en fazla 7 gün olabilir. |
| `greetingCategory` | Opsiyonel; bir `greetings` kategori anahtarı. Eşleşen kategori yoksa yok sayılır. |

Pakete yalnızca onaylı kayıtlar girer (§8.1: kaydetmek onaylamaktır). Sıralama `date`, ardından `id` ile yapılır. API yalnızca bugünden 30 gün öncesinden başlayan kayıtları yayınlar.

### 10.2 İstemci davranışı
- `days` **isteğe bağlı** bir pakettir. İlk açılış onu beklemez (§8.3).
- Liste, `days` kayıtları ile `ramadan` paketindeki onaylı yılların birleşimidir:
  - Ramazan başlangıcı (`start`),
  - `specialDays` içindeki Kadir, Arife ve Bayram (bayram 3 gün sürer).
- Aynı tarih ve aynı adlı iki kayıt tek kayıt olarak gösterilir.
- Hicri tarih cihazda `islamicUmmAlQura` takvimiyle hesaplanır ve `calc.defaults.hijriOffset` gün kadar kaydırılır. Bu değer tam sayıdır, −2…+2 aralığındadır; eksikse 0 sayılır.
- Bildirimler yalnızca cihazda kurulur. Sunucuya hiçbir şey gönderilmez (Anayasa I).

### 10.3 `config` bayrağı
| Bayrak | `false` ya da eksikken |
|---|---|
| `religiousDays` | Hicri tarih, yaklaşan gün satırı, Dini günler ekranı ve bildirimleri gizlenir ya da iptal edilir. |

### 10.4 Admin uçları
§5 ve §7.3 kurallarına tabidir.

| Uç | İş |
|---|---|
| `GET /admin/v1/religious-days` | Sayfalı liste (§7.4). `from` filtresi alır (`YYYY-MM-DD`). Sıralama tarihe göredir. |
| `POST /admin/v1/religious-days` | Alanlar: `name`, `type`, `date`, `endDate?`, `greetingCategory?`. Kural ihlali `422` ve Türkçe açıklama döner. |
| `PUT /admin/v1/religious-days/{id}` | Aynı alanlar. |
| `DELETE /admin/v1/religious-days/{id}` | Kaydı siler. |

`calc` ayarlarına `defaults.hijriOffset` alanı eklenir. Ayarlar sayfasında bu alan "Hicri takvim düzeltmesi" adıyla gösterilir, −2…+2 aralığındadır, varsayılanı 0'dır. `config` bayrak listesine `religiousDays` eklenir ve varsayılan değeri `true` olur. İstemci bayrak eksikse onu `false` sayar; yani bayrak ancak API yayınladığında açılır.

## 11. v1.5 — Hatim grubu (2026-12-27, #230)

Spec: `specs/022-hatim-grubu/spec.md`. Uygulamanın API'ye doğrudan yazdığı ikinci yer burasıdır (ilki §4). iOS ve Android aynı uçları kullanır.

### 11.1 Genel
- Kök: `{API_BASE_URL}/public/v1/hatim-groups`. Gövdeler JSON'dur, en fazla 8 KB. Yanıtlar `Cache-Control: no-store` taşır. Cookie, CSRF ve CORS kullanılmaz.
- **Üye anahtarı**: İstemci her grup için ayrı 32 rastgele bayt üretir ve base64url (dolgusuz, 43 karakter) gönderir. Sunucu yalnızca SHA-256 özetini saklar. Anahtarı istemci ürettiği için yanıtı kaybolan kurma ve katılma isteği aynı anahtarla güvenle yinelenir.
- Kurma, önizleme ve katılma dışındaki istekler `Authorization: Bearer <üye anahtarı>` taşır. Anahtar adresteki gruba ait değilse, grup yoksa ya da silinmişse yanıt hep aynı `404 group-gone`'dur.
- Üye anahtarı `/admin` uçlarında, yönetici oturumu bu uçlarda geçmez.
- **Loglanmaz**: gövde, `Authorization`, grup adı, takma ad, davet kodu, IP. Grup kullanımı metriğe eklenmez.
- **Davet kodu**: 8 karakter, alfabe `ABCDEFGHJKMNPQRSTUVWXYZ23456789`. Girişte büyük harfe çevrilir, boşluk ve tire atılır. Bağlantı: `https://app.huzur.cloudkit.com.tr/hatim/#K7RM4XPA`. Kod adresin parça bölümündedir; hiçbir sunucuya istek yolunda gitmez.
- **Metin**: Grup adı 1–40, takma ad 1–20 karakter. NFC'ye çevrilir, baştaki ve sondaki boşluk atılır, art arda boşluk teke iner. Harf, birleşen işaret, rakam, boşluk ve `. , ' ’ - & ( )` kabul edilir; noktadan hemen sonra harf ya da rakam gelemez (adres engeli). Uygunsuz sözcük listesi sunucudadır. Takma ad grup içinde Türkçe küçük harfe çevrilmiş hâliyle tektir.
- **Tarihler** `YYYY-MM-DD`'dir. `startsOn`, istemcinin seçili konumundaki gündür; sunucu UTC gününe göre `[bugün−1, bugün+1]` aralığını kabul eder.

### 11.2 Grup durumu
Kurma, katılma, okuma ve her değişiklik aynı gövdeyi döner:

```json
{
  "id": "3f0c…", "version": 42, "name": "Aile hatmi", "code": "K7RM4XPA",
  "round": 1, "startsOn": "2027-02-08", "term": { "kind": "ramadan", "hijriYear": 1448 },
  "completedRounds": 0,
  "me": "a1…", "founder": "a1…",
  "members": [ { "id": "a1…", "nickname": "Ayşe" } ],
  "juz": [ { "n": 1, "memberId": "a1…", "read": true, "given": false } ]
}
```

- `term.kind`: `ramadan` (`hijriYear`), `until` (`endsOn`) ya da `open`. Haftalık ve aylık istemcide `until`'e çevrilir. Ramazan günlerini istemci kendi takviminden okur. `endsOn`, `startsOn` ile `startsOn + 365` arasındadır.
- `juz` her zaman 1–30 sıralı 30 öğedir. Boş cüz: `memberId: null, read: false`. Ayrılmış üyenin okuduğu cüz: `memberId: null, read: true`. `given`, cüzü o üyeye kurucu verdiyse `true`'dur.
- `members` katılma sırasındadır. Katılma zamanı ve okuma zamanı tutulmaz ve dönmez.
- `completedRounds`: tamamlanmış önceki turlar, artı şu an 30 cüz okunduysa 1.
- `version` her değişiklikte artar. `GET` yanıtı `ETag: "<version>"` taşır; `If-None-Match` eşleşirse `304`.

### 11.3 Uçlar

| Uç | Yetki | Gövde → yanıt |
|---|---|---|
| `POST /` | yok | `{memberKey, name, nickname, startsOn, term}` → `201` durum |
| `POST /preview` | yok | `{code}` → `200 {name, startsOn, term, memberCount}` |
| `POST /join` | yok | `{memberKey, code, nickname}` → `200` durum |
| `GET /{id}` | üye | `200` durum ya da `304` |
| `POST /{id}/claims` | üye; `memberId` başkasıysa kurucu | `{round, juz: [7, 15], memberId?}` → `200` durum. Hepsi ya da hiçbiri |
| `PUT /{id}/juz/{n}` | kurucu | `{round, memberId}` → okunmamış cüzü aktarır |
| `DELETE /{id}/juz/{n}?round=` | sahibi ya da kurucu | Okunmamış cüzü boşa çıkarır |
| `PUT /{id}/juz/{n}/read?round=` | yalnızca sahibi | Okundu |
| `DELETE /{id}/juz/{n}/read?round=` | yalnızca sahibi | İşareti kaldırır |
| `POST /{id}/rounds` | kurucu | `{fromRound, startsOn, term}` → yeni tur; cüzler boşalır |
| `PATCH /{id}` | kurucu | `{name?, term?}` |
| `POST /{id}/code` | kurucu | Kodu yeniler |
| `PATCH /{id}/members/me` | üye | `{nickname}` |
| `DELETE /{id}/members/me` | üye | `204`. Tek üyeyse grup silinir |
| `DELETE /{id}/members/{memberId}` | kurucu | Üyeyi çıkarır, kodu yeniler |
| `PUT /{id}/founder` | kurucu | `{memberId}` |
| `POST /{id}/report` | üye | `{reason: "name" \| "nickname" \| "other"}` → `204`; üye başına bir kayıt |
| `DELETE /{id}` | kurucu | `204` |

- **Yineleme güvenlidir**: Zaten kendinde olan cüzü almak, okunmuşu okundu yapmak, boş cüzü boşa çıkarmak hata vermez ve `version`'ı artırmaz. Bilinen `memberKey` ile kurma ve katılma var olan durumu döner.
- **Yeni tur**, 30 cüz okununca, süre dolunca ya da `open` turda her zaman başlatılabilir. Süresi dolmamış eksik turda `409 round-active`. Sürenin dolduğuna sunucunun UTC gününe göre değil, istekteki `startsOn` gününe göre bakılır (`startsOn > endsOn`). `ramadan` için süre denetimi istemcidedir.
- Cüz alma tek işlemde koşullu güncellemedir; eş zamanlı isteklerden yalnızca biri kazanır.
- Üye sınırı 100'dür. Kurucu, grupta başkası varken ayrılamaz.

### 11.4 Hatalar
§7.4'teki `problem+json` biçimi.

| Durum | `type` sonu | Ek alan |
|---|---|---|
| `404` | `group-gone` | |
| `404` | `invalid-code` | Yanlış, eski ve silinmiş kod aynı yanıtı alır |
| `403` | `founder-only`, `owner-only` | |
| `409` | `juz-taken` | `juz: [7]`, `group`: güncel durum |
| `409` | `juz-read` (okunmuş cüz aktarılamaz ya da boşa çıkmaz), `stale-round` | `group`: güncel durum |
| `409` | `nickname-taken`, `group-full`, `founder-must-transfer`, `round-active` | |
| `422` | `validation`, `text-rejected` | `field` |
| `429` | `rate-limited` | `Retry-After` |

### 11.5 Hız sınırı
§7.6'daki tuzlu ve 24 saatlik IP özetiyle, Redis'te: geçersiz kod denemesi saatte 20, grup kurma saatte 20, önizleme ve katılma saatte 300. Mobil operatörlerde çok kişi aynı IP'yi paylaştığı için geçerli koda gevşek davranılır. Üye istekleri anahtar özeti başına dakikada 120.

### 11.6 Saklama ve silme
- Ayrılan ya da çıkarılan üyenin satırı (takma ad, anahtar özeti) hemen silinir. Silinen grubun bütün satırları hemen silinir; "silindi" kaydı tutulmaz.
- Günlük iş, 90 gündür değişmeyen grupları siler. Süre `max(son değişiklik günü, turun son günü)` ile başlar; `ramadan` turunda son gün `startsOn + 60` sayılır.
- Sunucuda zaman damgası olarak yalnızca son değişiklik **günü** tutulur.

### 11.7 `config` bayrağı
| Bayrak | `false` ya da eksikken |
|---|---|
| `hatimGroups` | Hatim grubu girişleri gizlenir, uçlara istek atılmaz. Davet bağlantısı "Bu özellik şu an kapalı" der. Veri silinmez. |

Sunucudaki varsayılanı `false`'tur; yayın günü panelden açılır.

### 11.8 Admin uçları
§5 ve §7.3 kurallarına tabidir. Cüz bilgisi, kod ve üye kimliği dönmez.

| Uç | İş |
|---|---|
| `GET /admin/v1/hatim-group-reports` | Sayfalı (§7.4): `{groupId, name, nicknames: [], reasons: {name, nickname, other}, lastReportedOn}` |
| `DELETE /admin/v1/hatim-group-reports/{groupId}` | Bildirimleri kapatır, grup kalır |
| `DELETE /admin/v1/hatim-groups/{groupId}` | Yalnızca bildirilmiş grubu siler |

### 11.9 Evrensel bağlantı
`https://app.huzur.cloudkit.com.tr/.well-known/apple-app-site-association`, `application/json`, yönlendirmesiz; yalnızca `/hatim/` yolunu açar. Sayfa kodu tarayıcıda parça bölümünden okur, hiçbir yere göndermez. Android `assetlinks.json` kendi işinde eklenir.

### 11.10 Canlı bildirim (rev. 2026-12-27, #250)
`GET /{id}/live`, WebSocket yükseltmesi. `Authorization: Bearer <üye anahtarı>` taşır; anahtar adrese yazılmaz.

- **İçerik**: Sunucu bağlantı kurulunca ve grup her değişince tek metin iletisi gönderir: `{"version": 42}`. Başka alan yoktur; istemci kendi sürümü küçükse durumu `GET /{id}` ile alır. Aynı sürüm birden çok kez gelebilir.
- **İstemci ileti göndermez**; gönderirse bağlantı `1003` ile kapanır.
- **Ret**: `404` üye değil ya da grup yok, `429` hız sınırı (§11.5 üye sınırı), `503` sunucu dolu, `403` tarayıcı kökeni. Gövde yoktur.
- **Kapanma**: Üyelik bitince ya da grup silinince `1008`. İstemci her kapanmada durumu bir kez `GET` ile alır, sonra 2 saniyeden başlayıp 60 saniyeye kadar artan, rastgele dağıtılmış aralıkla yeniden dener.
- **Sınır**: Üye başına 3 bağlantı; dördüncüsü en eskisini kapatır.
- **Canlılık**: Sunucu 25 saniyede bir ping gönderir, 70 saniye yanıt alamazsa kapatır.
- **Ne zaman**: Yalnızca grup ekranı açık ve uygulama öndeyken. Bağlantı yokken istemci 30 saniyede bir, varken 2 dakikada bir `GET` yapar.
- **Loglanmaz**: Bağlantının açılması, süresi ve kimin açtığı loga ya da metriğe yazılmaz.

## 12. v1.6 — İçerik detayı (2026-12-28, #260)
Ayrıntı: `specs/023-gunluk-icerik-detayi/spec.md`. Değişiklik eklemelidir: `detail` alanını tanımayan istemci öğeyi bugünkü gibi gösterir.

### 12.1 Paket şeması
`content` öğesine isteğe bağlı `detail` eklenir:
```json
{
  "grade": "Sahih Hadis",
  "fullText": "Osman -radıyallahu anh-’dan rivayet edildiğine göre…",
  "explanation": "…",
  "lessons": ["…"],
  "passage": [ { "sura": 94, "ayah": 5, "arabic": "…", "text": "…" } ],
  "credit": { "name": "HadeethEnc.com", "version": "1.0.1", "url": "https://hadeethenc.com/tr/browse/hadith/5913" }
}
```

| Alan | Kural |
|---|---|
| `credit.name` | Zorunlu, en fazla 80 karakter. Ekranda "Kaynak" satırında yazar. |
| `credit.version` | Opsiyonel, en fazla 20 karakter. Kaynak sürüm veriyorsa yazılır. |
| `credit.url` | Opsiyonel, yalnızca `https`, en fazla 300 karakter. İstemci göstermek ya da açmak zorunda değildir. |
| `grade` | Opsiyonel, en fazla 60 karakter. |
| `fullText`, `explanation` | Opsiyonel, en fazla 8000 karakter. |
| `lessons` | Opsiyonel, en fazla 20 madde; madde en fazla 1000 karakter. |
| `passage` | Yalnızca `kind: ayet`. 1–15 ayet; `sura` 1–114, `ayah` 1–286, `arabic` ve `text` dolu. |

`fullText`, `explanation`, `lessons` ve `passage` alanlarından en az biri doludur. Boş alan pakete yazılmaz.

### 12.2 İstemci davranışı
- Biçimi geçersiz `detail` yok sayılır; öğenin kendisi gösterilmeye devam eder.
- Uygulama kaynağa bağlanmaz. İçerik yalnızca imzalı paketten okunur (Anayasa I).

### 12.3 Admin uçları
- `POST` ve `PUT /admin/v1/content-items` gövdesi `detail` alır; kural ihlali `422`. Alan gönderilmezse detay silinir.
- `GET /admin/v1/content-items/draft?source=&ref=&translation=` kaynaktan taslak getirir, **kaydetmez**:
  - `source=hadeethenc`, `ref=5913`: Türkçe hadis, derece, açıklama, dersler. Kaynak hadis numarası vermediğinden `reference` boş döner; yönetici künyeyi yazmadan kaydedemez (Anayasa III).
  - `source=quranenc`, `ref=94:5-6`, `translation` (`turkish_shahin` varsayılan, `turkish_rwwad`, `turkish_shaban`): en fazla 15 ayet, meal sürümü `credit.version` alanında.
  - Yanıt: `{ kind, text, reference, source, detail }`. Bozuk `ref` `400`, kaynakta yoksa `404`, kaynak yanıt vermezse `502`.
- `GET /admin/v1/content-items/hadith-topics` → `[{ id, title, count, parentId }]`: HadeethEnc'in Türkçe hadisi olan konuları.
- `GET /admin/v1/content-items/hadith-topics/{topic}/hadiths?page=&size=` → sayfalı `{ id, title }`. `id`, taslak ucunun `ref` değeridir. İki uç da kaydetmez.
- **Ayet yenileme (panel):** `detail.passage` alanı olmayan ayet, künyesindeki sure ve ayetle taslak ucundan getirilir; yönetici eski ve yeni meali görüp tek tek onaylar. Künye ve `date` değişmez.
- Künyesi (kitap ve bölüm ya da numara) bilinmeyen hadis eklenmez; "Buhârî rivayet etmiştir" künye sayılmaz.
- API yalnızca `hadeethenc.com` ve `quranenc.com` adreslerine istek yapar.
- Kaynak metinleri değiştirilmez; kaynak ve sürüm yazılır. Bu, iki sitenin yeniden yayın şartıdır.
- **İzin (2026-12-29):** Kaynağın yayıncısı Türkçe mealler, hadisler ve açıklamaları için uygulamada ücretsiz ve çevrimdışı kullanım izni verdi; yazı proje sahibinde. Şartlar: metin aynen gösterilir, hadis açıklaması kısaltılmaz, kaynak metnin yanında yazar (mealde meal adı ve sürüm), içerik herkese ücretsizdir, her uygulama sürümünden önce kaynağın son sürümü alınır, bulunan hata yayıncıya bildirilir.

## 13. v1.7 — Kur'an metni (2026-12-28, #261)
Ayrıntı: `specs/024-cuz-okuma/spec.md`. Değişiklik eklemelidir: `quran` kind'ını tanımayan istemci onu yok sayar (§8.2).

### 13.1 Paket şeması
Onaylı metin yoksa paket `{}` olur. Varsa:
```json
{
  "file": { "sha256": "…", "bytes": 2293110 },
  "credit": { "name": "QuranEnc.com, Dr. Ali Özek ve diğerleri", "version": "1.0.1", "url": "https://quranenc.com/tr/browse/turkish_shahin" },
  "juz": [ [1, 1], [2, 142], "… 30 öğe" ]
}
```
- `credit` §12.1 kurallarına uyar. `juz`, 30 cüzün ilk ayetidir (`[sure, ayet]`), kesin artar ve `[1, 1]` ile başlar.
- Dosya `{PUBLIC_BASE_URL}/v1/quran/{sha256}.json` adresindedir, değişmez ve en fazla 4 MB'tır.

Dosya:
```json
{ "suras": [ { "name": "Fâtiha", "verses": [ ["Arapça", "Meal"], "…" ] }, "… 114 sure" ] }
```
Ayet numarası dizideki sıradır (1'den başlar). Metinler kaynaktakiyle aynıdır.

### 13.2 İstemci davranışı
- `quran` **isteğe bağlı** pakettir; ilk açılış onu beklemez (§8.3).
- Dosya yalnızca kullanıcı bir cüzü okumak isteyince indirilir. İstek hangi cüzün okunduğunu içermez.
- Özet, boyut, 114 sure ve 6.236 ayet denetlenir; tutmayan dosya bütünüyle atılır. Yeni dosya yerleşince eskisi silinir.
- Okuma yeri yalnızca cihazdadır.

### 13.3 `config` bayrağı
| Bayrak | `false` ya da eksikken |
|---|---|
| `quranReader` | Cüz okuma girişleri gizlenir, dosya indirilmez. |

Sunucudaki varsayılanı `false`'tur; ilmi inceleme (#39) bitince panelden açılır.

### 13.4 Admin uçları
- `GET /admin/v1/quran-texts`: kayıtlar, yeniden eskiye: `{ id, sha256, bytes, url, credit, juz, reviewed, reviewedBy, reviewedAt, createdAt }`.
- `POST /admin/v1/quran-texts`: `turkish_shahin` mealini QuranEnc'ten getirir, dosyayı üretip **taslak** kaydeder. Her surenin ayet sayısı tutmazsa ya da boş metin varsa `502`, hiçbir şey kaydedilmez. Aynı içerik mevcut kaydı döndürür.
- `POST /admin/v1/quran-texts/{id}/approve`, gövde `{ juz }`: metni ve cüz sınırlarını onaylar, önceki onaylı kaydın onayını kaldırır, yayını tetikler. Geçersiz `juz` `400`.
- `DELETE /admin/v1/quran-texts/{id}/approve`: onayı geri alır; paket `{}` olur.

## 14. v1.8 — İzinli hesaplardan toplama (2026-12-29, #264)
Yöneticinin panele eklediği ve sahibinden yayın izni alınmış TikTok ve Instagram hesaplarının yeni gönderileri taslak tebrik olur. Paket ve uygulamalar değişmez.

### 14.1 Kurallar
- Yalnız panele eklenen hesaplar izlenir. Etiket, arama ya da öneri taranmaz. Hesap eklemek için `permission` (iznin kimden, ne zaman, nasıl alındığı) zorunludur.
- Eklenen her öğe `reviewed: false` olur. Onay §8.1'deki gibi yalnız yöneticidedir.
- Açık her hesap 6 saatte bir denetlenir. Eklenen ya da elle denetlenen hesap hemen işlenir. Son 20 gönderinin yenileri tek denetimde alınır. Platform sunucuyu engellerse gönderilerin deneme sayısı artmaz.
- Bir gönderi bir kez eklenir. Taslağı silinen ya da elle zaten eklenmiş gönderi yeniden gelmez. Başarısız gönderi en çok 3 kez denenir.
- Açıklama (`alt`), gönderi metninden etiket, bağlantı ve simgeler ayıklanarak önerilir. Metinde özel gün geçiyorsa aynı anahtarlı kategori (`bayram`, `kandil`, `cuma`, `ramazan`), yoksa hesabın kategorisi seçilir.
- İzin geri çekilirse hesap, eklediği tebriklerle birlikte silinebilir.

### 14.2 Kaynaklar
| Platform | Yöntem |
|---|---|
| TikTok | `yt-dlp` hesap listesi; fotoğraflar listeden, videolar §9.7 yoluyla alınır. Oturum açılmaz. |
| Instagram | Meta Graph API Business Discovery. İzlenen hesap profesyonel olmalıdır. Platformun indirmeye kapattığı videolar (`media_url` yok) atlanır, başka yoldan alınmaz. |

İsteğe bağlı ortam değişkenleri: `INSTAGRAM_USER_ID`, `INSTAGRAM_ACCESS_TOKEN`. Boşsa Instagram hesapları denetlenmez ve hesapta bunu söyleyen bir hata görünür.

### 14.3 Admin uçları
| Uç | Açıklama |
|---|---|
| `GET /admin/v1/greeting-accounts` | `{ id, platform: tiktok\|instagram, handle, categoryKey, permission, enabled, checkedAt?, lastError?, imported, waiting, checking }`; `checking` denetim sırada ya da sürerken `true`, `imported` hesaptan eklenen, `waiting` onay bekleyen öğe sayısı. |
| `POST /admin/v1/greeting-accounts` | `{ platform, handle, categoryKey, permission, enabled? }`. `handle` başındaki `@` atılır, küçük harfe çevrilir. Aynı hesap `409`. |
| `PUT /admin/v1/greeting-accounts/{id}` | `{ categoryKey, permission, enabled }`. |
| `POST /admin/v1/greeting-accounts/{id}/check` | Hesabı hemen denetler, `202`; başarısız gönderilere yeniden hak tanır. Kapalı hesapta `409`. |
| `DELETE /admin/v1/greeting-accounts/{id}?withGreetings=false` | Hesabı siler; `true` ise eklediği bütün tebrikler de silinir. |

`GET /admin/v1/greetings` ek süzgeçleri: `reviewed` (true/false), `account` (hesap kimliği). Hesaptan gelen öğede `accountId` döner; pakete girmez.

### 14.4 Eleme (#267)
- Hesaplardan gelen, hazırlanmış ve onaylanmamış her öğe bir kez Gemini'ye sorulur. Tebriğe benzemeyen öğe `fit: false` olur ve nedeni `fitReason` alanına yazılır. Elle eklenen öğeler sorulmaz.
- Gemini **onay vermez**: `reviewed` yalnız yöneticinin işlemiyle değişir. Boş `alt` ve kategori için öneri yazılabilir.
- Gönderilen veri: öğenin en çok 3 karesi, kategori adları ve sabit ölçütler. Kullanıcı verisi, hesap adı ve bağlantı gönderilmez.
- İsteğe bağlı ortam değişkeni: `GEMINI_API_KEY`. Boşsa ya da servis yanıt vermezse öğe taslaklarda kalır.
- `GET /admin/v1/greetings`: `fit: false` öğeler yalnız `fit=false` süzgeciyle döner. `PUT /admin/v1/greetings/{id}` ayrılmış öğeyi geri alır (`fit: true`).
- Onaylanmamış bir öğe başka bir öğeye çok benziyorsa `similar: true` döner. `fit`, `fitReason` ve `similar` pakete girmez.
