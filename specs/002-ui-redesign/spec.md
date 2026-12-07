# Spec 002: Arayüz yeniden tasarımı ve CX metin revizyonu

Issue: #38 (UX-001) · İlgili issue: #39 (UX-002, ilmi inceleme) · Denetim: `docs/ux/ui-cx-denetimi.md`

## Neden
MVP arayüzü işlevsel ama şablon gibi görünüyor: her şey aynı kart, vurgu rengi her yerde, ikon kalabalığı, saniye saniye akan sayaçlar var ve ayet metinleri widget'ta kesiliyor. "Huzur" adı sükûnet vaat ediyor, ama arayüz acele ettiriyor ve kimliksiz duruyor.

## Karar
Görsel yön **"Vakte göre atmosfer"**:
- Yapı sade, kartsız ve tipografi öncelikli olacak.
- Zemin, o an içinde bulunulan vakte göre değişen sakin bir palet kullanacak.

Mockup yapılmayacak; doğrudan SwiftUI ile uygulanacak (kullanıcı kararı, 2026-12-07).

## Gereksinimler

### Görsel dil
- **UX-FR-001** Altı vaktin her biri için bir "atmosfer" tanımlanır: zemin (2 duraklı, düşük kontrastlı dikey geçiş), mürekkep (birincil metin), ikincil mürekkep ve vurgu rengi. Gündüz vakitlerinin (güneş, öğle, ikindi) koyu mod karşılığı vardır.
- **UX-FR-002** Vurgu rengi yalnızca üç yerde kullanılır: "şu anki vakit" göstergesi, birincil eylem düğmesi ve kıble hizalaması (003, K-FR-051: hizalıdayken ok vaktin vurgu rengini alır).
- **UX-FR-003** Kart (yuvarlatılmış zeminli kutu), kapsül çip ve rozet kullanılmaz. Gruplama boşluk, hizalama ve ince ayırıcı çizgilerle yapılır. İstisna: sistem `Form` / `List` kullanan Ayarlar ve şehir seçici.
- **UX-FR-004** Metin etiketlerinin başına dekoratif SF Symbol konmaz. İkon yalnızca anlamı tek başına taşıdığı yerde kullanılır: ayarlar dişlisi, konum oku, kıble pusulası (003, K-FR-050), Dynamic Island minimal görünümü.
- **UX-FR-005** Yazı tipi her yerde sistem yazı tipidir (SF Pro; kullanıcı kararı 2026-12-07, serif kaldırıldı). Saatler hafif ağırlıklı ve `monospacedDigit`. `design: .rounded` ve `design: .serif` kullanılmaz.

### Zaman gösterimi
- **UX-FR-010** Kalan süre varsayılan olarak saniyesiz ve göreli gösterilir: "1 sa 12 dk sonra", "12 dk sonra", "1 dakikadan az". Uygulama içinde dakikada bir güncellenir.
- **UX-FR-011** Widget, Live Activity ve Dynamic Island'da saniyeli sayaç (`Text(_, style: .timer)`) kullanılmaz. Birincil bilgi vaktin saatidir ("12:34"). Kalan süre ikincildir ve saniye içermez.

### Ekranlar
- **UX-FR-020 Ana ekran.** Tek bir kahraman alanı olur: sıradaki vaktin adı, saati ve kalan süre. Altında günün 6 vakti ayırıcılı sade bir liste olarak durur:
  - şu anki vakit vurgulu bir çizgi ve kalın yazıyla gösterilir,
  - geçmiş vakitler soluk gösterilir,
  - satırlarda bildirim rozeti olmaz.

  Daha altta "Günün ayeti" ve "Günün hadisi" tipografik bölümler olarak yer alır. Konum üst çubukta bir kez gösterilir ve dokunulunca şehir seçici açılır. Konum seçilmemişse boş durumda doğrudan bir "Şehir seçin" eylemi bulunur.
- **UX-FR-021 Onboarding (rev. 2026-12-07 #2).** İki adımlı akış; ayrı bir hoş geldiniz ekranı yoktur (kullanıcı uygulamayı zaten seçmiştir, ilk ekran doğrudan değer üretir). Üstte 2 parçalı ilerleme çubuğu ve 2. adımda geri düğmesi; eylemler alta sabitlenir.
  1. **Konum:** Gün yayı görseli (yay çizilerek açılır, vakit işaretleri sırayla belirir, sıradaki vakit nabız gibi atar). Başlık "Hangi şehirdesiniz?", gövde konumun yalnızca vakit hesabında kullanıldığını sade dille söyler. Eylemler: "Konumumu kullan" / "Şehri listeden seç". Şehir seçilince başlık "Vakitleriniz hazır" olur, şehir etiketi + "Değiştir" ve gerçek saatler gösterilir; birincil eylem "Devam et".
  2. **Bildirimler:** Kilit ekranı önizlemesi (saat = vakit saati, bildirim yukarıdan düşer). Gövde: "Her vakit girdiğinde kısa bir bildirim gönderelim. Rahatsız Etmeyin açıkken de ulaşır; istediğiniz zaman kapatabilirsiniz." Eylemler: "Bildirimlere izin ver" / "Şimdi değil". Reddedilmişse "Ayarlar'ı aç" + "Başla". İzin ikinci kez istenmez.
- **UX-FR-022 Ayarlar (rev. 2026-12-07).** Kademeli açılım (progressive disclosure): kök ekranda yalnızca gezinme satırları ve her satırda mevcut değerin özeti bulunur; tek ekranda düzenleme kontrolü olmaz.
  - Bölüm 1: **Konum** (özet: şehir) · **Bildirimler** (özet: "5 vakit açık" / "Kapalı") · **Günün ayeti ve hadisi** (özet: "08:00 · 20:00" / "Kapalı") · **Kilit ekranı** (özet: "Açık"/"Kapalı").
  - Bölüm 2: **Vakit hesaplama** (özet: "Diyanet"); alt bilgi: "Çoğu kullanıcının bunları değiştirmesi gerekmez."
  - Alt bilgi olarak uygulama sürümü ve gizlilik cümlesi.
  - Seçimler menü (pop-up) picker yerine onay işaretli listelerle yapılır; uzun seçenek adları satır içinde sıkışmaz, her seçeneğin altında kısa açıklama olabilir.
- **UX-FR-023 Bildirim durumu ekranı.** Ekranın başında tek cümlelik bir özet yer alır: "Bildirimler 14 Aralık'a kadar planlı" ya da sorunu ve eylemini söyleyen bir cümle. Teknik ayrıntılar (bekleyen sayısı / 64) altta "Ayrıntılar" bölümünde durur.

### Widget ve Live Activity
- **UX-FR-030** Sistem widget'ları (small, medium) zemin olarak şu anki vaktin atmosferini kullanır.
- **UX-FR-031** Küçük widget'ta konum, vakit adı, büyük saat ve kalan süre olur.
- **UX-FR-032** Orta "Bugünün vakitleri" widget'ının solunda kahraman alanı, sağında 6 vakitlik kompakt liste olur. Listede vurgulanan satır, kahraman alanındaki "Sıradaki" vakittir; geçmiş vakitler soluk gösterilir. Ayet içermez.
- **UX-FR-033** "Günün ayeti" widget'ı (medium ve accessoryRectangular) ayeti **asla kesmez**:
  - Metin alana sığmıyorsa yalnızca künye ve "Okumak için dokunun" gösterilir.
  - Sınırlar: medium ≤ 150 karakter, rectangular ≤ 70 karakter.
- **UX-FR-034** Dairesel kilit ekranı widget'ı, şu anki vakitten sıradakine ilerlemeyi gösteren dairesel bir ilerleme kullanır; ortada vakit adının kısaltması durur. Inline widget "Öğle 12:34" biçimindedir.
- **UX-FR-035** Live Activity ayet göstermez. Kilit ekranında vakit adı, saat, kalan süre ve ince bir ilerleme çizgisi olur. Dynamic Island görünümleri:
  - compact: ad ve saat,
  - expanded: ad, saat, ilerleme ve kalan süre,
  - minimal: dairesel ilerleme.

### Metin (CX)
- **UX-FR-040** Tüm arayüz metinleri cümle düzenindedir (sentence case). Ton sakin, saygılı ve kısadır, hitap "siz"dir. Dar alanda "10 dk", cümle içinde "10 dakika" yazılır.
- **UX-FR-041** "Doğrulanmış ayet" ifadesi kaldırılır.
- **UX-FR-042** İkindi seçenekleri "Asr-ı evvel (Diyanet)" ve "Asr-ı sânî" olarak adlandırılır. Bölüm adı "İkindi hesabı" olur.
- **UX-FR-043** Bildirim metinleri:
  - vakit: başlık "Öğle vakti", gövde "İstanbul · 12:34"
  - hatırlatma: başlık "Öğle vaktine 15 dakika kaldı", gövde "İstanbul · 12:34"
  - güneş: başlık "Güneş doğdu", gövde "İstanbul · 07:12 · Kerahat vakti başladı."
  - yedek: başlık "Bildirimler yakında duracak", gövde "Vakit bildirimlerinin sürmesi için Huzur'u bir kez açın."

  Konum yoksa gövdede yalnızca saat yer alır.
- **UX-FR-044** Widget boş durumu tek bir metin kullanır: "Şehrinizi seçmek için dokunun" (inline biçimi: "Huzur · Şehir seçin").
- **UX-FR-045** Dini hüküm ya da künye biçimi değiştiren metinler (kerahat süresi, "2/286" künye biçimi, meal kaynağı) bu spec'te **değiştirilmez**; #39'da ilmi incelemeye alınır.

### Kalite
- **UX-NFR-001** Her atmosferde birincil metin zemine karşı en az 4.5:1, ikincil metin en az 3:1 kontrast sağlar.
- **UX-NFR-002** Dynamic Type `xxxLarge` boyutunda ana ekran kırpılmadan kaydırılabilir kalır. VoiceOver etiketleri korunur.
- **UX-NFR-003** Hareket sakin olur: atmosfer geçişleri 0.6 sn'lik bir crossfade ile yapılır. "Hareketi azalt" açıksa animasyon olmaz.
- **UX-NFR-004** Yeni üçüncü parti bağımlılık eklenmez (Anayasa VI).

## Kabul kriterleri
- **AC-1** `RemainingTimeFormatter` testleri: 0–59 sn → "1 dakikadan az", 12 dk → "12 dk sonra", 72 dk → "1 sa 12 dk sonra", 120 dk → "2 sa sonra".
- **AC-2** `NotificationPlanner` testleri UX-FR-043 metinlerini doğrular.
- **AC-3** `DailyItem.fits(maxCharacters:)` testi; widget kesme yerine bu kontrolü kullanır.
- **AC-4** `swift test` yeşil, `xcodebuild` BUILD SUCCEEDED.
- **AC-5** Kod taramasında App ve Widgets'ta `style: .timer` ve `design: .rounded` sıfırdır; `RoundedRectangle` yalnızca düğme şekli için kullanılır.
- **AC-6** Simülatörde gündüz ve gece atmosferinde, açık ve koyu modda ana ekran, onboarding ve widget ekran görüntüleri alınır ve orkestratör tarafından gözden geçirilir.
