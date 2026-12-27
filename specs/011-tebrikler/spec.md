# Spec 011: Tebrikler

Issue: #133 · Sözleşme: `docs/platform/contract.md` §9 (#134) · Onaylı taslak: `docs/design/roadmap2-mockup.html` (Tebrikler sekmesi) · İlgili: #140 (alt gezinme, spec 012)

Sekme ve ekran uygulamada **Keşfet** adıyla görünür (#155).

## Neden
Kullanıcı cuma, kandil, bayram ve Ramazan günlerinde yakınlarına görsel ya da video göndermek için reklamlı sitelerde ve mesaj gruplarında arama yapıyor. Huzur bunları reklamsız, tek yerden, bir dokunuşla paylaşılacak biçimde sunar. İçerik panelden yönetilir; uygulama güncellemesi gerekmez.

## Terimler
- **Tebrik**: Paylaşılabilir tek bir görsel ya da video ve onun kategorisi, alt metni, tarih bilgisi. Paket kind'ı `greetings`, öğe türü `image` | `video`.
- **Poster**: Videonun oynamadan önce gösterilen karesi.
- **Akış**: Tam ekran, dikey sayfalı görünüm; her sayfada bir tebrik.
- **Favori**: Kullanıcının cihazında işaretlediği tebrik.

## Kullanıcı senaryoları
1. **Fatma, cuma sabahı.** Keşfet sekmesini açıyor, birkaç görsel kaydırıyor, beğendiğinde "Paylaş" ile aile grubuna resim olarak gönderiyor.
2. **Hasan, kandil akşamı.** Kategori kapsülünden "Kandil" seçiyor, bir görseli "İndir" ile Fotoğraflar'a kaydediyor.
3. **Emine, sık kullandığı görsel.** "Favori" ile işaretliyor; ertesi hafta "Favoriler"den hemen buluyor.
4. **Yusuf, çekmeyen yerde.** Daha önce indirilen görselleri görüyor ve paylaşabiliyor.

## Gereksinimler

### Gezinme ve akış
- **TB-FR-001** "Keşfet" alt gezinmede bir sekmedir (#140). Ekran tam ekran, dikey sayfalı akıştır: her kaydırma tek tebriğe oturur. Ayrı detay ekranı yoktur.
- **TB-FR-002** Görsel ya da video oranını koruyarak ekrana sığar; boşta kalan alan öğenin baskın rengiyle dolar.
- **TB-FR-003** Görsel iki parmakla akışın içinde yakınlaştırılır; bırakınca eski haline döner.
- **TB-FR-004** Küçük görsel hemen, tam boy gelince onun yerine gösterilir; videoda poster gösterilir. O gelene kadar baskın renkli yer tutucu görünür. Sonraki 2–3 öğenin görseli ya da posteri önden indirilir.
- **TB-FR-005** İndeks 20'şer gösterilir; sona yaklaşınca sonraki sayfa eklenir.
- **TB-FR-006** Aşağı çekerek yenileme paketleri yeniden denetler.
- **TB-FR-007** Alt gezinme bu sekmede kaydırınca küçülmez.

### Video
- **TB-FR-070** Akışta görünür olan video sessiz olarak kendiliğinden oynar ve döngüye girer. Dokununca ses açılır, yeniden dokununca kapanır. Sessizken cihazda çalan diğer ses kesilmez.
- **TB-FR-071** Video ekrandan çıkınca, sekme değişince ya da uygulama arka plana geçince durur. Aynı anda yalnızca bir video oynar.
- **TB-FR-072** Yalnızca bir sonraki videonun başı önden indirilir.
- **TB-FR-073** Video her zaman sessiz ve kendiliğinden oynar; yalnızca iOS "Video Ön İzlemelerini Otomatik Oynat" kapalıysa poster ve oynat düğmesi gösterilir. Düşük Veri Modu'nda sonraki video önden indirilmez.

### Kategori
- **TB-FR-010** Kategori seçici sol üstte, şehir seçici gibi tek cam (Liquid Glass) kapsül ve menüdür: Tümü, Cuma, Kandil, Bayram, Ramazan, ayraç, Favoriler.
- **TB-FR-011** "Tümü" ve "Favoriler" sabittir; aradaki kategoriler paketten sırasıyla gelir.
- **TB-FR-012** Kategori değişince akış başa döner.

### Eylemler
- **TB-FR-020** Sağ kenarda dikey üç düğme vardır: **Favori**, **Paylaş**, **İndir** (cam daire + kısa etiket).
- **TB-FR-021** Paylaş, görselin ya da videonun dosyasını (bağlantı değil) sistem paylaşım menüsüne verir. Filigran ya da metin eklenmez.
- **TB-FR-022** İndir, tam boy görseli ya da videoyu (video olarak) Fotoğraflar'a yalnızca ekleme izniyle kaydeder ve kısa bir onay gösterir. İzin reddedilmişse ne olduğunu söyler ve Ayarlar'a yönlendirir.
- **TB-FR-023** Tam boy dosya henüz inmediyse Paylaş ve İndir onu bekler; indirilemezse ne olduğunu ve ne yapılacağını söyler.

### Favoriler
- **TB-FR-030** Favori yalnızca cihazda tutulur; sunucuya hiçbir şey gönderilmez.
- **TB-FR-031** "Favoriler" yalnızca pakette bulunan ve görünürlük aralığındaki favorileri gösterir. Paketten kalkan öğe sessizce düşer, önbellekte olsa da gösterilmez.

### İçerik ve veri
- **TB-FR-040** İndeks imzalı `greetings` paketidir; imza, sha256 ve sürüm doğrulaması diğer paketlerle aynıdır. Tamamı indirilen dosyanın sha256'sı eşleşmezse dosya kullanılmaz; video akıtılarak oynatılırken paylaşma, indirme ve önbellek yalnızca doğrulanmış tam dosyayla yapılır (sözleşme §9.2).
- **TB-FR-041** Yalnızca bugün görünürlük aralığında olan tebrikler listelenir; sıralama sözleşme §9.2'deki gibidir.
- **TB-FR-042** İndirilen dosyalar boyut sınırlı (LRU) disk önbelleğinde tutulur.
- **TB-FR-043** `greetings` paketi isteğe bağlıdır: yokluğu uygulamanın ilk açılışını bekletmez.
- **TB-FR-044** `flags.greetings` kapalıyken sekme ve girişler gizlenir, dosya indirilmez.

### Durumlar
- **TB-FR-050** Çevrimdışı ve önbellek varken indirilmiş görseller ve tamamı inmiş videolar gösterilir; inmemiş videoda yalnızca poster görünür. Üstte "Çevrimdışı. İndirilen tebrikler gösteriliyor." notu çıkar.
- **TB-FR-051** Çevrimdışı ve indirilmiş içerik yokken: "Keşfet yüklenemedi. İnternet bağlantınızı kontrol edin." + "Tekrar dene".
- **TB-FR-052** Boş kategori: "Bu kategoride henüz bir içerik yok." + "Tüm tebrikleri göster". Boş favoriler: "Henüz favori tebriğiniz yok." + "Keşfet'e göz at".

### Ana sayfa önerisi
- **TB-FR-060** Cuma günü ya da bugünün tarihiyle işaretli tebrik varken ana sayfada sade bir satır görünür (kategori adıyla, ör. "Cuma tebrikleri ›", "Kandil tebrikleri ›"). Dokununca Keşfet ilgili kategoriyle açılır (sözleşme §9.3).
- **TB-FR-061** Satır `flags.greetingSuggestions` ile panelden kapatılır. Bildirim gönderilmez.

### Kalite
- **TB-NFR-001** Konum, kimlik ya da cihaz bilgisi gönderilmez; yeni SDK ve metrik sayacı yoktur (Anayasa I).
- **TB-NFR-002** VoiceOver öğenin `alt` metnini okur, düğmeler ve ses/oynat eylemleri etiketlidir; Dynamic Type, karanlık mod, Hareketi Azalt ve Saydamlığı Azalt desteklenir.
- **TB-NFR-003** 2000 öğelik indekste akış takılmadan kaydırılır; bellekte yalnızca görünür sayfa ve komşuları, en fazla iki video oynatıcı tutulur.
- **TB-NFR-004** Metinler String Catalog'dadır; teknik terim içermez.

## Arayüz
Ölçü, yerleşim ve durumlar için onaylı taslak esastır: kategori kapsülü sol üstte, eylem sütunu sağ altta, kategori adı ve kısa metin sol altta, üstte okunurluk gölgesi. Taslak yalnızca görsel sayfayı gösterir; videoda aynı yerleşime sessiz/sesli göstergesi ve gerektiğinde ortada oynat düğmesi eklenir.

## Kabul kriterleri
- **AC-1** Bir kaydırma akışı tam bir görsel ilerletir; 20. görselden sonra liste kesintisiz sürer (TB-FR-001, 005).
- **AC-9** Video görünür olunca sessiz oynar ve döner; dokununca ses açılır; sonraki sayfaya geçince durur (TB-FR-070, 071).
- **AC-10** Düşük Veri Modu'nda video yine kendiliğinden oynar ama sonraki video önden indirilmez; "Video Ön İzlemelerini Otomatik Oynat" kapalıysa poster ve oynat düğmesi görünür (TB-FR-073).
- **AC-2** `visibleUntil` dünü gösteren görsel listede yoktur, bugünü gösteren vardır (TB-FR-041).
- **AC-3** sha256'sı uymayan dosya gösterilmez ve önbellekte kalmaz (TB-FR-040).
- **AC-4** Favori, uygulama yeniden açılınca durur; paketten kalkan görsel Favoriler'de görünmez (TB-FR-030, 031).
- **AC-5** Paylaş menüsüne resim ya da video dosyası gider; İndir sonrası öğe Fotoğraflar'da resim ya da video olarak durur (TB-FR-021, 022).
- **AC-6** Manifest'te `greetings` yokken uygulama normal açılır; `flags.greetings: false` iken sekme görünmez (TB-FR-043, 044).
- **AC-7** Uçak modunda indirilmiş görseller ve videolar açılır ve paylaşılır (TB-FR-050).
- **AC-8** Cuma günü öneri satırı Cuma kategorisini açar; bayrak kapalıyken satır yoktur (TB-FR-060, 061).

## Kapsam dışı
- Kullanıcı yüklemesi, yorum, beğeni, sunucuya paylaşım/indirme sayısı gönderme.
- Görsel üzerine metin ekleme, düzenleyici, filigran.
- Ayrı detay ekranı, arama, GIF ya da canlı yayın.
- Videoda ileri sarma, süre çubuğu, kırpma; uyarlamalı (HLS) yayın.
- Bildirim, widget, iCloud senkronu.
- Sayfalı indeks (yalnızca 2000 öğe aşılırsa; sözleşme §9.2).
