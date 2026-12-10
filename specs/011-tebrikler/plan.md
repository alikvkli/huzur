# Plan 011: Tebrikler

## Mimari
Panel görseli yükler → API işler (üstveri silme, iki boy JPEG) → `images` paketi imzalanıp CDN'e yazılır → uygulama indeksi mevcut RemoteSync akışıyla, dosyaları gerektikçe indirir. Biçimin tek kaynağı `docs/platform/contract.md` §9.

### HuzurKit (`swift test` ile test edilir)
- `Remote/Manifest.swift`: `BundleKind.images`.
- `Remote/Bundles/ImagesBundle.swift` (yeni): paket modeli ve doğrulaması.
- `Remote/EffectiveRemoteConfig.swift`: `images` değeri ve doğrulayıcı dalı eklenir; **hazır olma koşuluna eklenmez** (TB-FR-043).
- `Remote/Bundles/ConfigBundle.swift`: `images`, `imageSuggestions` bayrakları; eksikse `true`.
- `Images/ImageFeed.swift`: kategori ve tarih penceresi filtresi, sıralama, 20'lik sayfalayıcı, öneri satırı seçimi (tarih parametre olarak verilir).
- `Images/ImageFileStore.swift`: `v1/images/{sha256}.jpg` indirme, sha256 doğrulama, `Caches` altında boyut sınırlı LRU (başlangıç sınırı 200 MB), aynı dosya için tek indirme.
- `Images/ImageFavoritesStore.swift`: `id` kümesi, `UserDefaults`; `DailyFavoritesStore` deseni.

### App
- `Views/Greetings/GreetingsView.swift`: dikey `ScrollView` + `.scrollTargetBehavior(.paging)`, `LazyVStack`.
- `Views/Greetings/GreetingPage.swift`: baskın renk, küçük → tam boy, iki parmakla yakınlaştırma, eylem sütunu.
- `Views/Greetings/GreetingCategoryMenu.swift`: şehir seçicideki kapsül deseni + `Menu`.
- Liquid Glass: `glassEffect` (iOS 26+); eski sürümlerde ve Saydamlığı Azalt açıkken malzeme/düz zemin.
- Paylaş: `ShareLink` ile dosya URL'i. İndir: `PHPhotoLibrary` (`.addOnly`) ile dosya verisinden ekleme; `NSPhotoLibraryAddUsageDescription`.
- Sekme: #141'in alt gezinmesine "Tebrikler" olarak eklenir.
- Ana sayfa: `Views/Home/GreetingSuggestionRow.swift`.

### API (`huzur-admin-api#46`) ve panel (`huzur-admin-web#53`)
Sözleşme §9.4–§9.6. Panel "Tebrikler" adıyla, sade Türkçe; sürükle-bırak yükleme, sıralama, onay anahtarı, kategori çekmecesi, uygulama önizlemesi.

## Kararlar
- Teknik ad `images`, görünen ad "Tebrikler".
- Tek akış ekranı; detay ekranı yok.
- Sayfalama istemcide; 2000 öğeye kadar tek indeks.
- Kategoriler paketten gelir; "Tümü" ve "Favoriler" uygulamadadır. Tohum dört kategoridir (`api#46`'daki "Genel" tohuma girmez, gerekirse panelden eklenir).
- Filigran yok.

## Riskler
- Eski uygulama sürümü: tanımadığı `images` kind'ını ve yeni bayrakları yok sayar.
- Bellek: büyük görseller ekran boyutuna küçültülerek çözülür, uzak sayfalar bırakılır.
- Yakınlaştırma ile sayfalı kaydırma çakışabilir: yakınlaştırma sürerken kaydırma kapatılır.
- `HuzurKit` public API değişir → App ve Widgets derlemesi doğrulanır.
- Alt gezinme (#141) gecikirse ekran hazır olsa da girişi olmaz; #141 önce gelmeli.
