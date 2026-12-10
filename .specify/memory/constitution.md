# Vakit — Proje Anayasası

Bu ilkeler tüm spec, plan ve görevlerin üstündedir. Bir spec bunlarla çelişirse spec değişir.

## I. Güven Önce Gelir (Reklamsız & Takipsiz)
- Uygulamada **hiçbir reklam SDK'sı ve üçüncü taraf analitik/izleme SDK'sı** bulunmaz.
- Konum cihazdan çıkmaz. Vakit hesabı cihazda yapılır.
- Hesap/kayıt zorunlu değildir; kullanıcı, cihaz ya da oturum tanımlayıcısı üretilmez ve gönderilmez.
- **Ağ kullanımı (rev. 2026-12-08, #51)** yalnızca iki biçimde olabilir; ayrıntı `docs/platform/contract.md`:
  1. **Remote config / içerik paketi:** Uygulama kendi CDN'imizden anonim, salt-okunur, Ed25519 ile imzalı JSON paketleri indirir. İstekte kimlik, konum ya da cihaz bilgisi yoktur; imzası doğrulanmayan paket kullanılmaz.
  2. **Anonim toplu metrik:** Yalnızca günlük sayaçlar (ör. "bugün uygulama açıldı", "bildirim izni açık") uygulama sürümü ve iOS ana sürümüyle gönderilir. Kimlik, konum, şehir, IP kaydı, zaman damgası hassasiyeti (gün altı) yoktur. Kullanıcı Ayarlar'dan kapatabilir. Sunucu IP adresini saklamaz ve loglamaz.
- App Privacy etiketi: *Data Not Linked to You* → yalnızca "Usage Data / Product Interaction". Bu iki madde dışındaki her ağ kullanımı anayasa değişikliği gerektirir.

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
- MVP kapsamı dar tutulur: vakitler, bildirimler, ayet/hadis, widget/Live Activity. Topluluk, alışveriş vb. eklenmez.
- Üçüncü parti bağımlılık yalnızca gerekçeli ise eklenir (MVP: sıfır).

## VII. Erişilebilirlik & Yerelleştirme
- Dynamic Type, VoiceOver, koyu mod desteklenir. Birincil dil Türkçe; metinler String Catalog'dadır.
