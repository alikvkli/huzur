# Vakit — Proje Anayasası

Bu ilkeler tüm spec, plan ve görevlerin üstündedir. Bir spec bunlarla çelişirse spec değişir.

## I. Güven Önce Gelir (Reklamsız)
- Uygulamada **hiçbir reklam SDK'sı ve üçüncü taraf analitik/izleme SDK'sı** bulunmaz. Tek istisna madde 3'teki Session Replay SDK'sıdır.
- Konum cihazdan çıkmaz. Vakit hesabı cihazda yapılır.
- **Kişisel ibadet kaydı cihazda kalır (rev. 2026-12-26, #224, #225).** Namaz, kaza, oruç, hatim ve zikir kayıtları sunucuya, metriğe ya da loglara yazılmaz. İki istisna vardır (rev. 2026-12-27): madde 3'teki ekran görüntülerinde görünen namaz, kaza ve zikir ekranları (#232) ve hatim grubu (#230). Hatim grubunda kullanıcı açık rızayla katıldığı grupta takma adını, aldığı cüzleri ve okundu işaretlerini sunucuyla paylaşır. Kişisel hatim bu istisnaya girmez; grup verisi metriğe ve loglara yine yazılmaz.
- Hesap/kayıt zorunlu değildir; kullanıcı ya da cihaz tanımlayıcısı üretilmez ve gönderilmez. Oturum tanımlayıcısı yalnızca madde 3'te, her kayıt için rastgele üretilir. Hatim grubunda her grup için ayrı ve rastgele bir üye anahtarı üretilir; cihazı ya da kişiyi gruplar arasında tanımlamaz (madde 4).
- **Ağ kullanımı (rev. 2026-12-27, #230)** yalnızca dört biçimde olabilir; ayrıntı `docs/platform/contract.md`:
  1. **Remote config / içerik paketi:** Uygulama kendi CDN'imizden anonim, salt-okunur, Ed25519 ile imzalı JSON paketleri indirir. İstekte kimlik, konum ya da cihaz bilgisi yoktur; imzası doğrulanmayan paket kullanılmaz.
  2. **Anonim toplu metrik:** Yalnızca günlük sayaçlar (ör. "bugün uygulama açıldı", "bildirim izni açık") uygulama sürümü ve iOS ana sürümüyle gönderilir. Kimlik, konum, şehir, IP kaydı, zaman damgası hassasiyeti (gün altı) yoktur. Kullanıcı Ayarlar'dan kapatabilir. Sunucu IP adresini saklamaz ve loglamaz.
  3. **Oturum kaydı (spec 018):** Ekran görüntüsü, dokunma konumu, cihaz modeli, iOS sürümü ve saat dilimi gönderilir. Varsayılan açıktır; kullanıcı Ayarlar'dan kapatabilir. Şehir ve yazılan metinler görüntü cihazdan çıkmadan örtülür; namaz, kaza ve zikir ekranları örtülmez (rev. 2026-12-27, #232). Geri bildirim ve anket yanıtı yalnızca kullanıcı gönderirse iletilir. Oruç ve hatim ekranları açıkken kayıt durur; çünkü dokunma konumu örtülü işareti ele verir (rev. 2026-12-26, #224, #225).
  4. **Hatim grubu (spec 022):** Yalnızca bir grup kuran ya da gruba katılan kullanıcıda, açık rızadan sonra çalışır. Konum, cihaz bilgisi, telefon, e-posta ve rehber gönderilmez. Grup ekranı açıkken sunucuyla canlı bağlantı (WebSocket) kurulabilir; yalnızca grubun sürüm numarasını taşır ve ekran kapanınca kapanır (rev. 2026-12-27, #250). Gruptan ayrılınca takma ad ve anahtar sunucudan silinir.
- App Privacy etiketi: *Data Not Linked to You* → "Usage Data / Product Interaction", "Usage Data / Other Usage Data", "Diagnostics / Performance Data" ve "User Content / Customer Support" (gönderilen geri bildirim ve anket yanıtı, #232). Hatim grubu yayınlanınca "User Content / Other User Content" ve "Identifiers / User ID" eklenir; bu ikisi için şüphede *Data Linked to You* seçilir. Bu dört madde dışındaki her ağ kullanımı anayasa değişikliği gerektirir.

## II. Güvenilirlik Bir Özelliktir
- Vakit bildirimi kaçırmak kritik hatadır. Bildirim planlayıcı iOS'un 64 bekleyen bildirim sınırını **açıkça modeller** ve test edilir.
- Uygulama, imzalı uzak paketlerin geçerli önbelleği hazır olduğunda çevrimdışı tam işlevlidir. Uygulama uzak config veya içerik paketi taşımaz. Geçerli önbellek yoksa ilk indirme yapılır. Ağ yokken bekleme ekranı gösterilir ve bağlantı gelince indirme kendiliğinden sürer. Vakit hesabı ve bildirim planlaması her zaman yereldir ve ağ isteği beklemez.

## III. Doğrulanmış Dini İçerik
- Her ayetin sure:ayet künyesi, her hadisin kaynak künyesi (eser, bölüm, numara) zorunludur.
- İçerik `reviewed: true` olmadan üretim derlemesine girmez. Meal metni lisansı kontrol edilir.
- Uydurma/zayıf rivayet kullanılmaz; şüpheli içerik çıkarılır.

## IV. Spec-Driven Development
- Akış: `spec.md` (NE/NEDEN) → `plan.md` (NASIL) → `tasks.md` (ADIMLAR) → kod.
- Her gereksinim bir kimlik taşır (`FR-xxx`, `NFR-xxx`) ve en az bir kabul kriteri / teste bağlanır.
- Spec'te olmayan davranış koda girmez; önce spec güncellenir.

## V. Test Önceliği
- İş mantığı (vakit hesabı, bildirim planlama, içerik seçimi) UI'dan bağımsız `VakitKit` paketinde yaşar ve `swift test` ile çalışır.
- Önce test, sonra uygulama (kırmızı → yeşil → refactor).

## VI. Sadelik
- MVP kapsamı dar tutulur: vakitler, bildirimler, ayet/hadis, widget/Live Activity. Topluluk, alışveriş vb. eklenmez. MVP sonrasında cihazda kalan kişisel ibadet takibi (namaz, kaza, oruç, hatim, zikir) kapsam içidir (rev. 2026-12-26). Davetle katılınan hatim grubu topluluk yasağının dışındadır; sohbet, sıralama ve herkese açık grup eklenmez (rev. 2026-12-27).
- Üçüncü parti bağımlılık yalnızca gerekçeli ise eklenir (MVP: sıfır).

## VII. Erişilebilirlik & Yerelleştirme
- Dynamic Type, VoiceOver, koyu mod desteklenir. Birincil dil Türkçe; metinler String Catalog'dadır.
