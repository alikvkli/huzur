# Plan 011: Tebrikler

## Mimari
Panel görsel ya da video yükler → API işler (üstveri silme; iki boy JPEG ya da ffmpeg ile MP4 + poster) → `greetings` paketi imzalanıp CDN'e yazılır → uygulama indeksi mevcut RemoteSync akışıyla, dosyaları gerektikçe indirir. Biçimin tek kaynağı `docs/platform/contract.md` §9.

### HuzurKit (`swift test` ile test edilir)
- `Remote/Manifest.swift`: `BundleKind.greetings`.
- `Remote/Bundles/GreetingsBundle.swift` (yeni): paket modeli (`image` | `video`, bilinmeyen tür atlanır) ve doğrulaması.
- `Remote/EffectiveRemoteConfig.swift`: `greetings` değeri ve doğrulayıcı dalı eklenir; **hazır olma koşuluna eklenmez** (TB-FR-043).
- `Remote/Bundles/ConfigBundle.swift`: `greetings`, `greetingSuggestions` bayrakları; eksikse `false` (eski paketlerde ve içerik yokken sekme gizli kalır).
- `Greetings/GreetingFeed.swift`: kategori ve tarih penceresi filtresi, sıralama, 20'lik sayfalayıcı, öneri satırı seçimi (tarih parametre olarak verilir).
- `Greetings/GreetingFileStore.swift`: `v1/greetings/{sha256}.jpg|.mp4` indirme, sha256 doğrulama, `Caches` altında boyut sınırlı LRU (başlangıç sınırı 300 MB, görsel + video), aynı dosya için tek indirme.
- `Greetings/GreetingFavoritesStore.swift`: `id` kümesi, `UserDefaults`; `DailyFavoritesStore` deseni.

### App
- `Views/Greetings/GreetingsView.swift`: dikey `ScrollView` + `.scrollTargetBehavior(.paging)`, `LazyVStack`.
- `Views/Greetings/GreetingPage.swift`: baskın renk, küçük → tam boy, iki parmakla yakınlaştırma, eylem sütunu.
- `Views/Greetings/GreetingVideoView.swift`: `AVPlayer` + `AVPlayerLooper`, sessiz başlar (`.ambient` oturum), görünürlüğe göre oynat/durdur; sonraki video için kısa `preferredForwardBufferDuration`. Düşük Veri Modu (`NWPathMonitor.isConstrained`) yalnızca önden indirmeyi kapatır; otomatik oynatma ayarı `UIAccessibility.isVideoAutoplayEnabled`.
- `Views/Greetings/GreetingCategoryMenu.swift`: şehir seçicideki kapsül deseni + `Menu`.
- Liquid Glass: `glassEffect` (iOS 26+); eski sürümlerde ve Saydamlığı Azalt açıkken malzeme/düz zemin.
- Paylaş: `ShareLink` ile dosya URL'i. İndir: `PHPhotoLibrary` (`.addOnly`) ile dosyadan resim ya da video olarak ekleme; `NSPhotoLibraryAddUsageDescription`.
- Sekme: #141'in alt gezinmesine "Tebrikler" olarak eklenir.
- Ana sayfa: `Views/Home/GreetingSuggestionRow.swift`.

### API (`huzur-admin-api#46`) ve panel (`huzur-admin-web#53`)
Sözleşme §9.4–§9.6. API imajına `ffmpeg` eklenir; dönüştürme arka plan işidir; multipart ve ters vekil gövde sınırı 200 MB'a göre ayarlanır. Panel "Tebrikler" adıyla, sade Türkçe; sürükle-bırak yükleme, sıralama, onay anahtarı, kategori çekmecesi, uygulama önizlemesi, videoda "Hazırlanıyor" ve hata durumu.

## Kararlar
- Teknik ad `greetings`, görünen ad "Tebrikler".
- Video akıtılarak oynatılır, HLS yok; sha256 tam dosyada doğrulanır (sözleşme §9.2).
- Tek akış ekranı; detay ekranı yok.
- Sayfalama istemcide; 2000 öğeye kadar tek indeks.
- Kategoriler paketten gelir; "Tümü" ve "Favoriler" uygulamadadır. Tohum dört kategoridir (`api#46`'daki "Genel" tohuma girmez, gerekirse panelden eklenir).
- Filigran yok.

## Riskler
- Eski uygulama sürümü: tanımadığı `greetings` kind'ını ve yeni bayrakları yok sayar.
- Bellek: büyük görseller ekran boyutuna küçültülerek çözülür, uzak sayfalar ve video oynatıcılar bırakılır.
- ffmpeg sunucuda CPU ve disk ister: aynı anda tek dönüştürme, yarım kalan iş açılışta yeniden kuyruğa alınır.
- Yakınlaştırma ile sayfalı kaydırma çakışabilir: yakınlaştırma sürerken kaydırma kapatılır.
- `HuzurKit` public API değişir → App ve Widgets derlemesi doğrulanır.
- Alt gezinme (#141) gecikirse ekran hazır olsa da girişi olmaz; #141 önce gelmeli.
