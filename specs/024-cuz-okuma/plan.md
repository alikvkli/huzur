# Plan 024: Hatimde cüz okuma

## API ve panel
- Panelde "Kur'an metni" sayfası: "Kaynaktan getir" 114 sureyi QuranEnc'ten okur, dosyayı üretir ve taslak olarak saklar. `ContentSourceHttp` yeniden kullanılır.
- Kayıt koşulu: 114 sure, 6.236 ayet, boş Arapça ya da meal yok. Metin değiştirilmez.
- Onaylanan (`reviewed: true`) dosya `{PUBLIC_BASE_URL}/v1/quran/{sha256}.json` adresinde durur.
- `quran` paketi isteğe bağlıdır: `{ "file": { "sha256", "bytes" }, "credit": {…}, "juz": [[1,1], …] }`. `juz`, 30 cüzün ilk ayetidir; ilmi incelemeden geçer ve uygulama güncellenmeden düzeltilebilir.
- `flags.quranReader` varsayılan `false`; inceleme bitince açılır.

## VakitKit ve `:core`
- `QuranText`: dosyayı çözer, ayet sayısını doğrular, `juz(_:starts:)` sure bölümlerini verir. Eksik dosya bütünüyle reddedilir.
- `QuranStore`: indirme, SHA-256 doğrulama, tek dosya saklama. Eski dosya, yenisi doğrulandıktan sonra silinir. Tebrik önbelleğinden (LRU) ayrıdır; sistem temizlerse yeniden iner.
- `QuranReaderStore`: cüz başına son ayet, meal ve yazı boyutu tercihi; yalnızca cihazda. "Hatim verisini sil" okuma yerlerini de siler.

## App
- `JuzReaderView` / `JuzReader`: tembel liste, sure başlığı, Arapça, isteğe bağlı meal, yazı boyutu, sonda "Okudum". Oturum kaydı durur.
- Girişler: `HatimView` ve `HatimGroupView`. Izgarada dokunma okundu işareti koymaya devam eder (HT-FR-010); "Oku" ana düğmenin altındadır.
- Arapça yazı tipi: önce sistem yazı tipi. İşaretler iki platformda doğru çizilmezse lisansı uygun bir Kur'an yazı tipi eklenir.

## Riskler
- Yanlış ayet göstermek en ağır hatadır: ayet sayısı ve özet üç yerde (panel, API, uygulama) denetlenir.
- Android'de sistem Arapça yazı tipi cihaza göre değişir; vakıf işaretleri en az üç cihazda denetlenir.
