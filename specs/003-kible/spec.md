# Spec 003: Kıble pusulası

Issue: #30 (R-001) · Dal: `issue/30-kible-spec` · Görsel dil: spec 002 ("vakte göre atmosfer")

## Neden
Kullanıcı namaz kılacağı yönü, reklamlı ve konumu sunucuya gönderen ayrı bir uygulama açmadan bulmak istiyor. Kıble, vakitten sonra namaz uygulamasından en çok beklenen ikinci bilgi. Huzur'un güven ilkesi (Anayasa I) burada da geçerlidir: yön cihazda hesaplanır, konum cihazdan çıkmaz.

## Kullanıcı senaryoları
| ID | Senaryo | Öncelik |
|---|---|---|
| KS-1 | Telefonu düz tutarım; ekran kıbleyi gösterir, telefonu çevirdikçe yön güncellenir. | P1 |
| KS-2 | Kıbleye hizalandığımda bakmadan anlarım (hafif titreşim). | P1 |
| KS-3 | Konum izni vermedim; seçtiğim şehre göre kıble yine gösterilir. | P1 |
| KS-4 | Pusula hatalıysa (manyetik parazit) uyarılırım ve nasıl düzelteceğimi öğrenirim. | P1 |
| KS-5 | VoiceOver ile "sağa 30 derece dönün" gibi bir tarifle kıbleyi bulurum. | P1 |
| KS-6 | Pusulası olmayan cihazda kıble açısını sayı olarak görürüm. | P2 |

## Gereksinimler

### Hesap
- **K-FR-001** Kıble açısı, kullanıcının koordinatından Kâbe'ye (21.4225° K, 39.8262° D) giden büyük daire rotasının başlangıç kerterizidir. Değer gerçek kuzeye göre saat yönünde, [0, 360) aralığında derece olarak verilir:
  `θ = atan2(sin Δλ, cos φ₁·tan φ₂ − sin φ₁·cos Δλ)`.
- **K-FR-002** Hesap, HuzurKit'te UI ve CoreLocation'dan bağımsız saf bir fonksiyondur. Aynı girdi her zaman aynı çıktıyı verir.
- **K-FR-003** Kâbe'ye 1 km'den yakın konumda pusula yerine "Kâbe'nin yakınındasınız" mesajı gösterilir; bu mesafede açı anlamsızdır.
- **K-FR-004** Konum kaynağı öncelik sırası: (1) son bilinen cihaz konumu (izin varsa ve uygulama bunu daha önce almışsa), (2) kayıtlı `SavedLocation` (seçili şehir). Kıble ekranı açılınca yeni konum isteği yapılmaz (Q4 kararı). Hangisinin kullanıldığı ekranda küçük bir satırla yazılır ("İstanbul'a göre").

### Yön ve doğruluk
- **K-FR-010** Cihaz yönü `CLLocationManager` başlık güncellemelerinden alınır. Konum biliniyorsa **gerçek kuzey** (`trueHeading`), değilse veya `trueHeading < 0` ise manyetik kuzey (`magneticHeading`) kullanılır ve "Manyetik kuzeye göre" notu gösterilir.
- **K-FR-011** Ekrandaki kıble oku = kıble açısı − cihaz başlığı. Ekran yönü (portrait) sabittir; `headingOrientation = .portrait`.
- **K-FR-012** Doğruluk `headingAccuracy` ile üç düzeyde gösterilir: iyi (≤ 15°), zayıf (15°–30°), güvenilmez (> 30° veya < 0). "Zayıf" ve "güvenilmez" durumunda kısa bir kalibrasyon ipucu gösterilir ("Telefonu havada 8 çizerek hareket ettirin, mıknatıs ve metalden uzaklaşın").
- **K-FR-013** Sistem kalibrasyon ekranı yalnızca doğruluk "güvenilmez" iken istenir (`locationManagerShouldDisplayHeadingCalibration`). Aynı oturumda bir kez.
- **K-FR-014** Başlık güncellemesi yalnızca kıble ekranı görünürken çalışır; ekran kapanınca veya uygulama arka plana geçince durdurulur.
- **K-FR-015** Başlık değerleri dairesel düşük geçiren filtreyle yumuşatılır (359°→1° geçişi sıçrama yapmaz).

### Hizalama ve haptik
- **K-FR-020** |kıble − başlık| ≤ 5° ise "hizalı" durumdur. Çıkış eşiği 8°'dir (histerezis, titreme önlenir).
- **K-FR-021** Hizalı duruma girişte bir kez hafif haptik (`.sensoryFeedback(.alignment)` veya eşdeğeri) çalınır. Hizalı kalındıkça tekrar edilmez; çıkıştan sonra yeni girişte tekrar edilir. Ayrı bir haptik ayarı yoktur; iOS sistem haptik ayarına uyulur (Q3 kararı).
- **K-FR-022** Doğruluk "güvenilmez" iken haptik çalınmaz ve hizalı durum gösterilmez.

### Kullanılamayan durumlar
- **K-FR-030** `CLLocationManager.headingAvailable() == false` (pusulasız cihaz, simülatör): ekran oku göstermez; kıble açısını sayı olarak ve tarif olarak gösterir ("Kıble, kuzeyden saat yönünde 152°"). Simülatör bu yolu kullanır; ayrıca DEBUG derlemede sahte başlık sağlayıcısıyla ok ekranı önizlenebilir.
- **K-FR-031** Konum yok (izin yok ya da son konum bilinmiyor) ve şehir de seçilmemişse: "Kıbleyi bulmak için şehrinizi seçin" + "Şehir seçin" eylemi (mevcut şehir seçici açılır).
- **K-FR-032** Konum izni reddedilmişse kayıtlı şehir kullanılır (K-FR-004); izin tekrar istenmez. Konum isteği yalnızca izin `notDetermined` iken ve kullanıcı ekranda "Konumumu kullan" dediğinde yapılır.
- **K-FR-033** Pusula izni ayrı bir izin değildir; ek izin metni gerekmez.

### Erişilebilirlik ve hareket
- **K-FR-040** VoiceOver: pusula tek bir erişilebilirlik öğesidir. Etiket yön tarifidir: "Kıble sağınızda, 30 derece" / "Kıble solunuzda, 45 derece" / "Kıbleye dönüksünüz" / "Kıble arkanızda". Açı en yakın 5°'e yuvarlanır; |açı| ≤ 5° "dönüksünüz", |açı| > 135° "arkanızda" olur. Duyuru yalnızca 10°'lik dilim değişince ve en sık 2 sn'de bir yapılır; her başlık değişikliğinde konuşulmaz.
- **K-FR-041** Doğruluk düzeyi ve kalibrasyon ipucu VoiceOver'da okunur. Dynamic Type `xxxLarge`'da metinler kırpılmaz; pusula küçülür, metin alta akar.
- **K-FR-042** "Hareketi azalt" açıksa ok dönüşü animasyonsuz (doğrudan) güncellenir, hizalı durum geçişi crossfade yerine anlık olur. Yumuşatma filtresi yine uygulanır.

### Ekran ve yerleşim
- **K-FR-050** Giriş noktası: ana ekran üst çubuğunda, ayarlar dişlisinin solunda pusula simgesi (UX-FR-004 kapsamında anlamı tek başına taşıyan ikon). Dokununca tam ekran sayfa (`sheet`, büyük detent) açılır.
- **K-FR-051** Görsel: zemin şu anki vaktin atmosferi (UX-FR-001). Ortada ince çizgili bir kadran (yalnızca K işareti ve 30°'lik çentikler, ink 0.12), kıble oku ink renginde. Hizalı durumda yalnızca ok, o anki vaktin vurgu (accent) rengine geçer; kadran halkası değişmez (UX-FR-002'deki "kıble hizalaması" vurgu kullanımı, Q2 kararı). Altında açı ("152°", hafif ağırlık, `monospacedDigit`), konum satırı ve doğruluk satırı. Kart, rozet, Kâbe illüstrasyonu yok; sistem yazı tipi (UX-FR-005).
- **K-FR-052** Metinler String Catalog'dadır, cümle düzenindedir, hitap "siz"dir (UX-FR-040). Dini ifadeler ("cihet-i kıble" vb.) #39 ilmi incelemesinden onay almadan hiçbir ekranda gösterilmez; ilk sürümde yön yalnızca "Kıble" ve derece/tarif olarak anlatılır (Q5 kararı).

### Gizlilik
- **K-FR-060** Konum ve başlık verisi cihazda işlenir, saklanmaz (kayıtlı şehir hariç), ağa gönderilmez. Yeni SDK veya ağ erişimi eklenmez (Anayasa I, VI).
- **K-FR-061** `NSLocationWhenInUseUsageDescription` metni kıbleyi de kapsayacak şekilde güncellenir: "...namaz vakitlerini ve kıble yönünü cihaz üzerinde hesaplamak için...".

## Kabul kriterleri
- **K-AC-1 (K-FR-001)** Kıble açısı ±0.5° içinde: İstanbul (41.0082, 28.9784) → 151.6°; Ankara (39.9334, 32.8597) → 160.2°; Van (38.5012, 43.3729) → 191.1°; New York (40.7128, −74.0060) → 58.5°; Cakarta (−6.2088, 106.8456) → 295.2°; Medine (24.4672, 39.6111) → 176.2°.
- **K-AC-2 (K-FR-001)** Çıktı her zaman [0, 360) aralığındadır; kutup ve antimeridyen yakınında NaN üretmez.
- **K-AC-3 (K-FR-003)** Kâbe koordinatında ve 500 m uzağında "yakın" sonucu döner.
- **K-AC-4 (K-FR-011, K-FR-015)** Göreli açı ve dairesel yumuşatma: başlık 350° → 10° geçişinde çıktı 0° üzerinden geçer, 180° savrulmaz.
- **K-AC-5 (K-FR-020, K-FR-021)** Hizalama durum makinesi: 6° → 4° girişte tek haptik olayı; 4° ↔ 7° salınımında yeni olay yok; 9° çıkış, sonra 3° yeni olay.
- **K-AC-6 (K-FR-012)** Doğruluk sınıflandırması: −1 → güvenilmez, 10 → iyi, 20 → zayıf, 40 → güvenilmez.
- **K-AC-7 (K-FR-040)** Tarif metni (en yakın 5°'e yuvarlanır): göreli +30° → "Kıble sağınızda, 30 derece"; −47° → "Kıble solunuzda, 45 derece"; ±3° → "Kıbleye dönüksünüz"; 170° → "Kıble arkanızda". Duyuru yalnızca 10°'lik dilim değişince ve en sık 2 sn'de bir yapılır.
- **K-AC-8** `swift test` yeşil; `xcodebuild` BUILD SUCCEEDED; kod taramasında yeni üçüncü parti bağımlılık ve ağ çağrısı yok.
- **K-AC-9** Simülatörde K-FR-030 yolu ve DEBUG sahte başlıkla ok ekranı (hizalı/hizasız, açık/koyu, AX5) ekran görüntüleri alınır; cihazda gerçek pusulayla bilinen bir yöne karşı manuel kontrol yapılır.

## Kapsam dışı
Harita üzerinde kıble çizgisi, AR/kamera görünümü, güneş/ay ile kıble tayini, Apple Watch, widget.

## Kararlar (2026-12-07)
- **Q1 Giriş noktası:** Ana ekran üst çubuğunda, ayarlar dişlisinin solunda pusula ikonu. Ana ekranın altına metin satırı eklenmez. UX-FR-004'teki izinli ikon listesine pusula ikonu eklendi (K-FR-050).
- **Q2 Vurgu rengi:** Hizalı durumda ok, o anki vaktin accent rengini alır ve bir kez haptik verilir. UX-FR-002'ye "kıble hizalaması" üçüncü vurgu kullanımı olarak eklendi (K-FR-021, K-FR-051).
- **Q3 Haptik ayarı:** Ayrı haptik ayarı yok; iOS sistem haptik ayarı geçerlidir (K-FR-021).
- **Q4 Konum tazeliği:** Kıble ekranı açılınca konum yeniden istenmez. Son bilinen cihaz konumu ya da seçili şehir kullanılır (K-FR-004, K-FR-031, K-FR-032).
- **Q5 Hizalama eşiği:** Hizalama eşiği ±5°. "Cihet-i kıble" gibi dini ifadeler #39 ilmi incelemesine bağlıdır; onay gelmeden metin gösterilmez (K-FR-052).
