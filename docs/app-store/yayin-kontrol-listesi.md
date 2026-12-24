# Yayın öncesi kontrol listesi (#26, #59 RC-T42)

Elle/cihazda yapılacak adımlar; işaretlenmemiştir, yayın sahibi tamamlar.

## Otomatik (CI + yerel)
`scripts/check-dependencies.sh` (CI: `dependency-scan`): paket bağımlılığı yok, yalnızca Apple import'ları, PrayerTimes/Notifications → Remote yok, `URLSession` yalnızca Remote istemcilerinde, Privacy Manifest'ler App Privacy yanıtlarıyla tutarlı.
Ek olarak: `cd Packages/VakitKit && swift test`, `xcodegen generate && xcodebuild … build`.

## App Store Connect girişi
- [ ] Ad, alt başlık, tanıtım, anahtar kelimeler, açıklama, sürüm notu: `docs/app-store/metadata-tr.md`
- [ ] **Oturum kaydı (#223):** Guideline 2.5.14 (açık rıza ve görünür gösterge) ve KVKK kararı verildi; saklama süresi gizlilik politikasında
- [ ] App Privacy: veri toplanıyor → Usage Data / Product Interaction + Other Usage Data, Diagnostics / Performance Data, Data Not Linked to You, izleme yok, amaç Analytics (`docs/privacy/app-privacy-etiketi.md`); başka tür işaretlenmez
- [ ] Privacy Policy / Support / Marketing URL'leri canlı ve 200 dönüyor
- [ ] Ekran görüntüleri (6.9" yeterli) `docs/app-store/screenshots/`
- [ ] Uygulama ikonu: `docs/app-store/icon/AppIcon.svg` kaynak; Assets'teki 1024 px ikon güncel
- [ ] Yaş sınırı 4+, kategori Lifestyle/Reference, telif adı

## Uçtan uca manuel tur (RC-T42, staging yayınına karşı)

**10 Aralık 2026 · iPhone 17 Pro, iOS 27.0**

- [x] İmzalı manifest ve paketler — Simülatör canlı CDN manifestini (`2026-12` anahtarı) kabul edip kaydetti. Kısıtlı ağda sekiz paket ertelendi. Canlı CDN'den alınan paketlerin sekizi de `URLProtocol` ile beslenen istemci turunda kabul edildi. Değiştirilmiş manifest önbelleği bozmadan reddedildi. Staging ortamı kurulu değil (`api-staging` DNS/TLS yok, uygulama kullanmıyor); tur canlı uç noktaya karşı yapıldı.
- [x] Çevrimdışı açılış — Geçici simülatör derlemesinde erişilemeyen uç nokta `offline` üretti. Boş önbellekle gömülü içerik, doğrulanmış paketlerle önbellek kullanıldı. Her iki açılışta vakitler göründü, çökme veya hata döngüsü gözlenmedi. Bildirim teslimi gerçek cihaz kontrolünde.
- [x] Düşük Veri modu — RC-FR-062 testi manifest isteğinin kısıtlı ağa açık kaldığını, paket isteğinin atlandığını ve tam turdaki paket isteğinde `allowsConstrainedNetworkAccess = false` olduğunu doğruladı. Hücresel (pahalı) ağ bilinçli olarak kısıtlanmaz; RC-FR-062 yalnızca Düşük Veri Modu'nu (`isConstrained`) kapsar (spec netleştirildi).
- [ ] Anonim kullanım istatistiği yeni kurulumda açık ve `/metrics` isteği günde en fazla bir kez gönderiliyor. Ayarlar'dan kapatıldığında `/metrics` isteği gönderilmiyor.
- [ ] Konum izni verilmeden şehir seçerek kullanım; konum hiçbir isteğe girmiyor (proxy ile doğrula)
- [ ] Bildirim, widget ve Live Activity gerçek cihazda

## Bildirim doğrulaması (#27, T-048, FR-022/FR-025/AC-2) — gerçek cihaz
Otomatik kısım (simülatör, `./scripts/test-notifications.sh`): ≤64 bekleyen bildirim, yedek bildirimin en sonda olması, öncelik sırası, `timeSensitive`/`active` seviyeleri, BGAppRefresh işleyicisinin planı yenilemesi (`NotificationDeviceFreeTests`). Aşağıdakiler yalnızca gerçek cihazda yapılır.

Hazırlık: gerçek iPhone'a Debug/TestFlight derlemesi kur, bildirim iznini ver, şehir seç, tüm vakitleri ve 15 dk hatırlatmayı aç, ayet + hadis + kerahat bildirimlerini aç.

**64 sınır gözlemi**
- [ ] Ayarlar → Bildirim durumu: bekleyen sayısı ≤ 64 görünüyor ve "son bildirim tarihi" ileride
- [ ] Ayarı değiştirip (ör. hatırlatma süresi) geri al; sayı 64'ü aşmıyor, tekrarlanmıyor
- [ ] Cihaz saatini (Ayarlar → Genel → Tarih ve Saat, otomatik kapalı) 3-4 gün ileri al, uygulamayı aç: plan yenilenir, sayı ≤ 64
- [ ] Saati geri otomatiğe al; bildirimler bozulmadan sürüyor

**Günlerce açmama / yedek bildirim**
- [ ] Planı kur, uygulamayı 7+ gün açma (veya saati plan sonuna yakın bir güne ilerlet, uygulamayı açma)
- [ ] Son vakit bildirimlerinden sonra "Bildirimler yakında duracak — Vakit'i bir kez açın" bildirimi geliyor
- [ ] Bildirime dokununca uygulama açılıyor ve plan yenileniyor (sayı tekrar ≈ 64, yedek ileri taşınıyor)

**Odak modu / sessiz mod**
- [ ] Ayarlar → Bildirimler → Vakit: "Zamana duyarlı bildirimler" açık; Bildirim durumu satırı bunu doğruluyor
- [ ] Odak (Rahatsız Etme) açıkken: vakit, hatırlatma ve yedek bildirimi (zamana duyarlı) görünüyor/ses çıkarıyor
- [ ] Aynı Odak modunda ayet/hadis ve kerahat bildirimi (normal seviye) sessize düşüyor, Bildirim Merkezi'nde birikiyor
- [ ] "Zamana duyarlı" izni kapatılınca vakit bildirimi Odak'ta bastırılıyor; uygulamadaki sağlık satırı uyarı veriyor
- [ ] Sessiz mod (zil düğmesi) açıkken ezan sesi çalmıyor (iOS davranışı), titreşim/banner geliyor; "Alarm olarak çal" açık vakitte (iOS 26+) alarm çalıyor

**Arka plan yenileme (BGAppRefresh)**
- [ ] Ayarlar → Genel → Arka Plan Uygulama Yenileme açık; 1-2 gün uygulamayı açmadan kullan, ardından Bildirim durumunda "son bildirim tarihi" ilerlemiş (kendiliğinden yenilenmiş)
- [ ] (İsteğe bağlı, Xcode bağlıyken) LLDB: `e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.cloudkit.vakit.app.refresh"` → plan yenilenir
