# Huzur — Proje Anayasası

Bu ilkeler tüm spec, plan ve görevlerin üstündedir. Bir spec bunlarla çelişirse spec değişir.

## I. Güven Önce Gelir (Reklamsız & Takipsiz)
- Uygulamada **hiçbir reklam SDK'sı, analitik/izleme SDK'sı** bulunmaz.
- Konum cihazdan çıkmaz. Vakit hesabı cihazda yapılır. App Privacy etiketi: *Data Not Collected*.
- Hesap/kayıt zorunlu değildir.

## II. Güvenilirlik Bir Özelliktir
- Vakit bildirimi kaçırmak kritik hatadır. Bildirim planlayıcı iOS'un 64 bekleyen bildirim sınırını **açıkça modeller** ve test edilir.
- Uygulama çevrimdışı tam işlevlidir.

## III. Doğrulanmış Dini İçerik
- Her ayetin sure:ayet künyesi, her hadisin kaynak künyesi (eser, bölüm, numara) zorunludur.
- İçerik `reviewed: true` olmadan üretim derlemesine girmez. Meal metni lisansı kontrol edilir.
- Uydurma/zayıf rivayet kullanılmaz; şüpheli içerik çıkarılır.

## IV. Spec-Driven Development
- Akış: `spec.md` (NE/NEDEN) → `plan.md` (NASIL) → `tasks.md` (ADIMLAR) → kod.
- Her gereksinim bir kimlik taşır (`FR-xxx`, `NFR-xxx`) ve en az bir kabul kriteri / teste bağlanır.
- Spec'te olmayan davranış koda girmez; önce spec güncellenir.

## V. Test Önceliği
- İş mantığı (vakit hesabı, bildirim planlama, içerik seçimi) UI'dan bağımsız `HuzurKit` paketinde yaşar ve `swift test` ile çalışır.
- Önce test, sonra uygulama (kırmızı → yeşil → refactor).

## VI. Sadelik
- MVP kapsamı dar tutulur: vakitler, bildirimler, ayet/hadis, widget/Live Activity. Topluluk, alışveriş vb. eklenmez.
- Üçüncü parti bağımlılık yalnızca gerekçeli ise eklenir (MVP: sıfır).

## VII. Erişilebilirlik & Yerelleştirme
- Dynamic Type, VoiceOver, koyu mod desteklenir. Birincil dil Türkçe; metinler String Catalog'dadır.
