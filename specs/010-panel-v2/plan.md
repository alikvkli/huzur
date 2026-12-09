# Plan: 010 — Panel v2

## Sıra ve paralellik
```
A Sözleşme + tohum verisi (huzur)  ──┬─> B API (huzur-admin-api)
                                     ├─> C Panel (huzur-admin-web)   B ile paralel, sözleşmeye göre mock API ile
                                     └─> D iOS (huzur)               B ile paralel, tohum verisinden üretilen paketlerle
B + C + D ─> E Dağıtım ve uçtan uca duman testi
```

## A. Sözleşme ve tohum verisi (huzur)
- `docs/platform/contract.md`: yeni türler `dhikr` ve `calc`, `cities.items`, `content.date`, `copy` artık metin taşıyor, `config.flags` genişliyor, otomatik yayın (K2), onay uçları panelde kullanılmıyor, ses lisansı yok.
- `scripts/export-seed.swift` (ya da Python): uygulama kaynaklarından `docs/platform/seed/{content,dhikr,ramadan,cities,calc,copy,config}.json` üretir. Tohum verisi sözleşme şemasına uyar ve şema testiyle doğrulanır.

## B. API
- Kaydet = `reviewed:true`. Approve/unapprove uçları geriye uyum için kalabilir, panel bunları çağırmaz.
- `AutoPublisher`: kayıt olayından sonra 5 sn debounce ile `ReleaseService.publish()` çağrılır, aynı anda tek yayın yapılır. `GET /admin/v1/releases/status` → `{ state: idle|publishing|failed, lastPublishedAt, error? }`.
- Yeni kaynaklar: `/admin/v1/dhikr`, `/admin/v1/calc` (tekil belge), `/admin/v1/cities` (81 il, `city-overrides` yerine), `/admin/v1/copy-strings` tüm anahtarlar (anahtar listesi tohumdan gelir, ekran grubu alanı `group`).
- `content-items.date` (opsiyonel, aynı tarihte tek öğe).
- Ses: lisans alanı ve private bucket yüklemesi kaldırılır.
- Flyway + `SeedLoader`: tablo boşsa `seed/*.json` (classpath'e kopyalanır) yüklenir.

## C. Panel
- `design.md`'ye göre yeni iskelet ve sayfalar. Yayınla sayfası, onay modalı ve `ReviewStatusTag` kaldırılır. Üst çubuğa yayın durumu eklenir (`releases/status` 3 sn'de bir sorgulanır, yalnızca yayın sürerken).
- Mevcut testler uyarlanır. e2e kritik akış: giriş → ayet düzenle → kaydet → durum "güncel".

## D. iOS
- `DhikrBundle`, `CalcBundle` eklenir, `CitiesBundle.items` desteklenir. `copy` her anahtar için metin taşır (`RemoteCopy.string(key, default:)`), `RamadanCopy` onay kapısı kalkar.
- Hesaplama: `CalculationMethod` tablosu, `Kerahat` süreleri ve `UserSettings` varsayılanları `calc` paketinden gelir. Yöntem, ikindi hesabı, temkin/açı, Ramazan modu ve Ramazan tarihleri kullanıcı ayarı değildir; yalnızca panelden (`calc`, `flags.ramadanMode`) gelir (#117). Kişisel tercihler (bildirim, hatırlatma, şehir, görünüm) kullanıcıda kalır.
- `ContentBundle.date` ile o güne sabitlenmiş içerik.
- Yeni bayraklar ilgili ekranları açıp kapatır.
- `scripts/fetch-default-bundles.sh`: derlemede `remote_defaults/*.json` backend'den (ya da tohumdan) üretilir. `content_tr.json`, `ramadan_tr.json`, `dhikr_tr.json`, `TurkishCities.swift` kaldırılır.
- T-045 (String Catalog) ile ilişki: katalog yedek olarak kalır, panelden gelen metin onun önüne geçer.

## E. Dağıtım
Dokploy'a API ve panel dağıtılır. Uçtan uca: panelde değişiklik → manifest → simülatörde uygulama.

## Riskler
- Yanlış `calc` değeri bütün vakitleri bozar. Bunun için API tarafında aralık doğrulaması yapılır (açı 10–20°, temkin −10…+10 dk, kerahat 0–60 dk). iOS paketi doğrulayamazsa önceki pakete döner.
- 364 metin anahtarı iki repoda tutarlı kalmalı. Anahtar listesinin kaynağı tohum dosyasıdır. iOS testi, katalogdaki her anahtarın tohumda bulunduğunu doğrular.
