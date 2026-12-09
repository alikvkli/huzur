# Görevler: 010 — Panel v2

`[T]` = önce test yazılır. `[P]` = paralel çalışabilir (ayrık repo ya da dosya kümesi).

## Faz A — Sözleşme ve tohum verisi (huzur)
- [ ] PV-T01 Sözleşmeyi güncelle: `dhikr`, `calc`, `cities.items`, `content.date`, metin taşıyan `copy`, yeni bayraklar, otomatik yayın, ses lisansının kaldırılması
- [x] PV-T02 [T] Tohum verisi dışa aktarımı: `docs/platform/seed/*.json` ve şema testi

## Faz B — API (huzur-admin-api) [P]
- [ ] PV-T10 [T] Kaydet = reviewed. `AutoPublisher` (5 sn debounce, tek yayın) ve `releases/status` durumu
- [ ] PV-T11 [T] `dhikr` kaynağı ve paketi
- [ ] PV-T12 [T] `calc` kaynağı ve paketi, aralık doğrulaması
- [ ] PV-T13 [T] `cities` 81 il (`city-overrides` yerine) ve paketi
- [ ] PV-T14 [T] `copy-strings` tüm anahtarlar, `group` alanı, boş metin = katalog
- [ ] PV-T15 [T] `content-items.date`
- [ ] PV-T16 [T] Ses: lisansı kaldır
- [ ] PV-T17 [T] Flyway ve `SeedLoader` (tablo boşsa tohum verisini yükle)

## Faz C — Panel (huzur-admin-web) [P]
- [ ] PV-T20 İskelet: tema, Sider ve logo, Header yayın durumu. Yayınla sayfasını ve onay arayüzünü kaldır
- [ ] PV-T21 Ayet ve Hadis (Calendar, Bu hafta, Tümü, Drawer)
- [ ] PV-T22 Zikirler · PV-T23 Ramazan · PV-T24 Duyurular · PV-T25 Ezan Sesleri
- [ ] PV-T26 Vakitler · PV-T27 Metinler · PV-T28 Özellikler · PV-T29 Şehirler · PV-T30 Kullanım
- [ ] PV-T31 [T] e2e: giriş → düzenle → kaydet → "Uygulama güncel"

## Faz D — iOS (huzur) [P]
- [x] PV-T40 [T] `DhikrBundle`, `CalcBundle`, `CitiesBundle.items`, `ContentBundle.date`
- [x] PV-T41 [T] `calc` paketini vakit, kerahat ve varsayılan ayarlara bağla (kullanıcı ayarı önceliklidir)
- [x] PV-T42 [T] `RemoteCopy`: her anahtar için uzak metin, yoksa katalog. `RamadanCopy` onay kapısını kaldır
- [x] PV-T43 [T] Yeni bayraklarla ekranları aç/kapat
- [x] PV-T44 Derlemede gömülü varsayılan paketleri üret. Elle yazılmış JSON'ları ve `TurkishCities.swift`'i kaldır

## Faz E — Dağıtım
- [ ] PV-T50 Dokploy dağıtımı ve uçtan uca duman testi
