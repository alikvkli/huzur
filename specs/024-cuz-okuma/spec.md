# Spec 024: Hatimde cüz okuma

Issue: [#261](https://github.com/alikvkli/huzur/issues/261) · Önkoşul: spec 020, 022 · İlmi inceleme: #39

**Yayın koşulu.** Kod `quranReader` bayrağı kapalı olarak birleşir. Bayrak iki koşulla açılır:
1. Mealin uygulamada yayınlanmasına izin verildi (28 Aralık 2026, ürün sahibinin bildirimi). Yazılı izin ürün sahibinde saklanır.
2. Arapça metin, yazı tipi ve cüz sınırları ilmi incelemeden geçer (#39). QuranEnc metni Medine mushafı imlasındadır; Türkiye'de yaygın mushafın imlası ve bazı cüz başlangıçları farklı olabilir.

## Neden
Hatim yalnızca cüz işaretler; okumak için başka bir uygulama ya da mushaf gerekir.

## Gereksinimler
- **CO-FR-001** Kişisel hatimde sıradaki cüz, grupta kullanıcının cüzü bir kartta durur: ayet aralığı, kalınan yer, ana eylem "Okumaya başla / devam et", ikinci eylem "Okudum". Okuma ekranından önceki, sonraki ya da listeden seçilen cüze geçilebilir.
- **CO-FR-002** İki görünüm vardır. "Mushaf" (varsayılan): Arapça kesintisiz akar, ayete dokununca meali altta açılır. "Ayet ve meal": her ayetin altında meali yazar. Görünüm ve yazı boyutu cihazda saklanır. Ekran okuyucu açıkken metin ayet ayet gezilir.
- **CO-FR-003** Son okunan ayet cihazda saklanır; cüz yeniden açılınca oradan sürer. Okumak cüzü kendiliğinden işaretlemez; sonda "Okudum" önerilir.
- **CO-FR-004** Metin ilk "Oku"da bir kez indirilir, sonra bütün cüzler çevrimdışı açılır.
- **CO-FR-005** Kaynak ve meal sürümü ekranda yazar.
- **CO-FR-007** Arapça iki uygulamada da Amiri Quran (SIL OFL 1.1) ile çizilir. İndirilen metin değişmez; yalnızca çizimde QuranEnc'in açık tenvin kodları (U+0657, U+065E, U+0656) aynı işaretlerin Unicode kodlarına (U+08F0, U+08F1, U+08F2) çevrilir. Eşleme #39 incelemesine girer.
- **CO-FR-006** Oturum kaydı bu ekranda durur (spec 019).
- **CO-FR-010** Ayraç, ekranın üstündeki ayete ya da dokunulan ayete konur; ayetin numara gülü vurgu rengiyle dolar. "Git" panelinin "Ayraçlar" bölümünde en son konan başta, ayetin ilk sözleriyle cam kartlarda listelenir; oradan açılır ve kaldırılır. Yalnızca cihazdadır; "Hatim verisini sil" ayraçları da siler.
- **CO-FR-011** Mushaf görünümünde sağ kenardaki işaret okunan satırı gösterir. Kaydırırken yerinde durur, durunca yanındaki satıra oturur; parmakla başka satıra çekilir ve çekerken ayetin adı yazar. Okuma yeri bu satırdır: ekran yeniden açılınca aynı satır, aynı yükseklikte işaretin yanındadır ve kısa süre belirir. Yazı boyutu değişse de satır, ayetin içindeki yerinden bulunur. Ayet ve meal görünümünde okuma yeri ekranın üstündeki ayettir.
- **CO-FR-012** Önceki ve sonraki cüze geçerken sayfa kitap gibi kıvrılır; alttaki düğmelerle ya da metni yana çekerek. Sonraki cüz soldan sağa, önceki cüz sağdan sola çevrilir. Yarıda bırakılan sayfa yerine döner. Hareketi azaltma ayarı açıksa kıvrılma yerine sade geçiş olur.
- **CO-FR-009** Sure adı yalnızca surenin başladığı yerde yazar; ortasından süren sure üst başlıkta görünür. Alt çubukta önceki ve sonraki cüz adıyla, ortada okunan ayet yazar. Kaydırırken yalnızca başlık, sayaç ve ilerleme güncellenir; metin yeniden dizilmez.
- **CO-FR-008** Üst başlık "Git" panelini açar: sure ve ayet tekerlekleri ya da cüz listesi. Seçilen ayetin cüzü o ayetten açılır; mushaf görünümünde ayet işaretlenir ve meali görünür. Sayfa numarası, Türkiye mushaf düzeninin kaynağı doğrulanınca eklenir.

## Dağıtım (sözleşme §13)
Yeni `quran` kind'ı tek bir Kur'an dosyasının SHA-256 özetini, boyutunu ve kaynağını taşır; dosya ayrı indirilir. İstemci özeti tutmayan dosyayı kullanmaz.

Tek dosya seçildi, çünkü 6.236 ayetin Arapçası ve meali yaklaşık 2,3 MB'tır (ölçüm: QuranEnc `turkish_shahin` 1.0.1). Ayrıca 30 ayrı dosyada istek adı okunan cüzü sunucuya gösterirdi; tek dosyada göstermez.

## Kapsam dışı
Ses, tefsir, arama, mushafın sayfa ve satır düzeni.
