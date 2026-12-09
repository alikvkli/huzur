# Spec 010: Panel v2 ve backend'den yönetilen içerik

Durum: Onaylandı (tasarım dili ve taslak, kullanıcı, 2026-12-09)
Repolar: `huzur` (iOS + sözleşme), `huzur-admin-api`, `huzur-admin-web`
Taslak: [`mockup.html`](mockup.html) · Tasarım dili: [`design.md`](design.md)

## Neden
- Panel boş. Uygulamadaki içerik (28 ayet/hadis, 5 Ramazan yılı, 5 zikir, 81 il, hesaplama tabloları, 364 metin) uygulamaya gömülü ve backend'de yok.
- Panel kullanışsız: yazı ağırlıklı, küçük simgeli. Onay ve gözden geçirme adımları tek yöneticiyi gereksiz yere yoruyor.
- Ezan sesi yüklemede lisans belgesi zorunluluğu gereksiz.
- Hedef: Uygulamada yapılandırılabilen her şey panelden yönetilsin ve backend'den imzalı paketle gelsin.

## Kapsam

### K1. Tek kaynak backend
Uygulamadaki her içerik ve yapılandırılabilir değer backend'de tutulur. Uygulama son indirdiği paketi saklar. İlk kurulumda internet olmayabilir. Bu yüzden derleme sırasında backend'in o anki paketleri uygulamaya gömülür. Elle yazılmış gömülü JSON'lar kaldırılır.

| Grup | Paket türü | Değişiklik |
|---|---|---|
| Ayet, hadis | `content` | Var. Opsiyonel `date` alanı eklenir: o güne sabitlenmiş içerik. Sabitlenmemiş günlerde mevcut sıra kuralı geçerli. |
| Zikirler | `dhikr` **(yeni)** | `{ items: [{ key, name, target, source, sortOrder }] }`. `target` 0 = hedefsiz, 1…9999. |
| Ramazan | `ramadan` | Var. Uygulama `specialDays`'i okur. Kodda türetilen tarihler yalnızca yedek olarak kalır. |
| Duyurular | `announcements` | Değişmez. |
| Şehirler | `cities` | `items: [{ plateCode, name, latitude, longitude, elevation, featured }]` eklenir (81 il). `overrides` kaldırılır, düzeltme doğrudan `items` üzerinde yapılır. |
| Hesaplama | `calc` **(yeni)** | `methods[{ id, name, fajrAngle, ishaAngle, ishaInterval, temkin{imsak,gunes,ogle,ikindi,aksam,yatsi} }]`, `kerahat{ afterSunrise, beforeNoon, beforeSunset }` (dk), `defaults{ method, asr, verseTime, hadithTime }`, `reminderOptions[]`, `sahurReminderOptions[]` |
| Metinler | `copy` | Uygulamanın tüm metin anahtarları (String Catalog anahtarları, uygulama ve widget). `strings["<key>"].tr` doluysa uygulama onu kullanır, boşsa katalogdaki metin kullanılır. |
| Özellikler | `config` | `flags` genişler: `tracking`, `kerahat`, `dailyContent`, `favorites`, `widgets`, `announcements` (+ mevcutlar). |
| Ezan sesleri | ses varlıkları | Lisans belgesi kaldırılır. |

**Karar (#117):** Davranışı belirleyen değerler kullanıcıya bırakılmaz. Hesaplama yöntemi, ikindi hesabı, temkin/açı ve Ramazan modu/tarihleri yalnızca `calc`, `ramadan` paketi ve `config.flags.ramadanMode` ile belirlenir; uygulamada bunlar için kullanıcı ayarı yoktur. Kişisel tercihler (bildirim, hatırlatma süresi, sahur, şehir/konum, görünüm) kullanıcıda kalır.

Kodda kalanlar (içerik değil, platform sınırı): 64 bildirim sınırı, alarm bütçesi, kıble hizalama eşikleri, kayıt saklama süreleri, senkron aralıkları.

### K2. Kaydet = uygulamada
- Yönetici kaydı onay sayılır. Kaydedilen her öğe `reviewed: true` olur. Ayrı onay adımı, "kontrol ettim" kutusu, gözden geçirme ekranı ve Yayınla sayfası yoktur.
- API her kayıttan sonra yayını kendisi tetikler. Ard arda gelen kayıtlar yaklaşık 5 saniye içinde tek bir yayında toplanır. İmzalı paket ve manifest süreci değişmez.
- Panel üst çubukta tek bir durum gösterir: "Uygulama güncel" ya da "Gönderiliyor…". Hata olursa ne olduğu ve ne yapılacağı yazar.
- Anayasa III'ün iki şartı formda zorunlu alan olarak korunur: künye (ayette sure:ayet, hadiste eser/bölüm/numara) ve zikirde kaynak. Künyesi olmayan kayıt kaydedilemez.

### K3. Veri aktarımı
Uygulamanın şu anki verisi bir kerelik backend'e aktarılır: `content_tr.json`, `ramadan_tr.json`, `dhikr_tr.json`, `TurkishCities.swift`, `CalculationMethod` tablosu, `Kerahat` süreleri, `UserSettings` varsayılanları, iki `Localizable.xcstrings`. Bu kaynaklardan `docs/platform/seed/*.json` üretilir. API ilk açılışta tablo boşsa bu tohum verisini yükler. Panel ilk açılışta dolu gelir.

Ramazan yılları ve zikirler şu an `reviewed:false`. Yönetici panelde bunları açıp kaydedince onaylanmış olurlar. Panel bu kayıtları "Eksik" listesinde gösterir.

### K4. Panel arayüzü
Tasarım dili `design.md`'de, tıklanabilir taslak `mockup.html`'de. Sayfalar:
- **İçerik:** Ayet ve Hadis, Zikirler, Ramazan, Duyurular, Ezan Sesleri.
- **Uygulama:** Vakitler, Metinler, Özellikler, Şehirler.
- **Durum:** Kullanım.

Logo uygulamanın ikonudur: `docs/app-store/icon/AppIcon.svg`.

## Kapsam dışı
Çoklu yönetici, rol, denetim kaydı, geri alma, sürüm farkı, gösterge paneli API'si, yük ölçümü.

## Kabul ölçütleri
1. Temiz kurulumda panel açıldığında yukarıdaki bütün gruplar gerçek veriyle dolu.
2. Panelde bir ayet düzeltilip kaydedildiğinde en geç 1 dakika içinde yeni manifest yayınlanır ve uygulama bir sonraki senkronda metni gösterir.
3. Uygulama internetsiz ilk açılışta gömülü paketlerle çalışır, elle yazılmış JSON yoktur.
4. Panelde kerahat süresi, varsayılan yöntem, bir metin ve bir özellik anahtarı değiştirildiğinde uygulama davranışı buna göre değişir (iOS testleri).
5. Ezan sesi yalnızca ses dosyasıyla yüklenebilir.
6. Panel, `design.md`'deki bileşen kurallarına uyar. Onay ya da gözden geçirme adımı yoktur.
