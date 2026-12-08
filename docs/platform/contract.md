# Huzur Platform Sözleşmesi (v1)

Bu belge iOS uygulaması (`huzur`), admin API (`huzur-admin-api`) ve admin paneli (`huzur-admin-web`) arasındaki tek doğruluk kaynağıdır. Üç repodaki spec'ler buna referans verir; değişiklik önce burada yapılır (issue #51). Anayasa I/II'ye tabidir.

## 1. Bileşenler

| Bileşen | Teknoloji | Görev |
|---|---|---|
| `huzur-admin-api` | Java 21, Spring Boot 3, PostgreSQL (Flyway), Redis, S3 (MinIO) | Yönetim API'si, yayın (paket üretme + imzalama), anonim metrik toplama |
| `huzur-admin-web` | React 18, TypeScript, Vite, Ant Design 5 (+ ProComponents), TanStack Query | Tek yöneticili panel; nginx ile servis edilir |
| `huzur` (iOS) | HuzurKit `RemoteConfigClient`, `MetricsClient` (yalnızca URLSession) | Paket indirme, imza doğrulama, önbellek, gömülü varsayılan; günlük sayaç gönderimi |
| Dağıtım | Docker, Dokploy | `api` ve `web` iki ayrı servis |

Gizli bilgiler (DB, Redis, S3, imza özel anahtarı, admin parolası) **yalnızca Dokploy ortam değişkenlerinde** durur; repoda, spec'te, örnek dosyada gerçek değer bulunmaz. Örnek dosyalar `.env.example` biçiminde yalnızca anahtar adlarını içerir.

## 2. Ortam değişkenleri (adlar)

`DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `REDIS_HOST`, `REDIS_PORT`, `SPRING_DATA_REDIS_PASSWORD`, `STORAGE_ENDPOINT`, `STORAGE_ACCESS_KEY`, `STORAGE_SECRET_KEY`, `STORAGE_PUBLIC_BUCKET` (= `huzur-public`), `STORAGE_PRIVATE_BUCKET` (= `huzur-private`), `PUBLIC_BASE_URL` (CDN/public bucket kökü), `SIGNING_PRIVATE_KEY` (Ed25519, PKCS#8 base64), `ADMIN_USERNAME`, `ADMIN_PASSWORD_HASH` (bcrypt), `ADMIN_TOTP_SECRET` (opsiyonel), `JWT_SECRET`, `CORS_ALLOWED_ORIGINS`.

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

- Canonical JSON: anahtarlar alfabetik sıralı, boşluksuz, UTF-8 (RFC 8785 JCS).
- Uygulama gömülü açık anahtar(lar)la `keyId` üzerinden doğrular. Anahtar rotasyonu için uygulamada en fazla 2 açık anahtar bulunur.
- Paket dosyasının SHA-256'sı manifest'teki değerle eşleşmezse paket reddedilir.
- `minAppVersion` uygulamanın sürümünden büyükse paket yok sayılır (o kind için önceki önbellek/gömülü varsayılan kullanılır).

### 3.2 Paket içerikleri (özet şema)

- **config:** `{ "flags": { "ramadanMode": true, "liveActivity": true, "qibla": true, "metrics": true }, "minSupportedAppVersion": "1.0.0", "updateMessage": null | { "title", "body", "url" } }`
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

- Kimlik doğrulama: tek yönetici. `POST /admin/v1/auth/login` (kullanıcı adı + parola + opsiyonel TOTP) → kısa ömürlü JWT (HttpOnly cookie) + yenileme. Hız sınırı ve kilitleme.
- Kaynaklar (CRUD + taslak/onaylı durum): `/admin/v1/flags`, `/content-items`, `/ramadan-years`, `/copy-strings`, `/announcements`, `/city-overrides`, `/audio-assets`.
- Yayın: `POST /admin/v1/releases` (seçilen kind'lar için paket üret, imzala, S3'e yaz, manifest'i güncelle), `GET /admin/v1/releases`, `POST /admin/v1/releases/{id}/rollback`.
- Metrik raporu: `GET /admin/v1/metrics?from&to&groupBy=day|appVersion|osMajor`.
- Denetim kaydı: her yazma işlemi `audit_log` tablosuna (kim, ne, ne zaman, önce/sonra) yazılır.
- OpenAPI: `/v3/api-docs`; web istemcisi bu şemadan tip üretir.
- `reviewed` alanı yalnızca açık bir "Onayla" eylemiyle `true` olur; onaylayan ve tarih kaydedilir. Dini içerikte onay tek yönetici tarafından verilir (karar 2026-12-08); ilmi inceleme kaydı `reviewNote` alanında tutulur.

## 6. Sürümleme

Sözleşme `v1`. Kırıcı değişiklik `v2` yoluyla yapılır; uygulama en az bir önceki şemayı okuyabilmelidir.
