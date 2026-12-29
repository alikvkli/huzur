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
- `JuzReaderView` / `JuzReader`: üstte cüz ve ayet, altta önceki/sonraki cüz ve ilerleme, sonda "Okudum". Cüz ve görünüm alttan açılan panellerdedir. Oturum kaydı durur.
- Mushaf görünümü iOS'ta `UITextView` (iki yana yaslama), Android'de tek `Text` ile çizilir; okuma yeri ekranın üstündeki satırdan bulunur.
- `QuranIndex`: sure adları ve ayet sayıları uygulamadadır; metin inmeden aralık ve ilerleme gösterilir. İnen metin bu sayılarla da doğrulanır.
- Android, iOS'un tasarım dilini izler: yuvarlak cam düğme, alttan panel, bölmeli seçici.
- Girişler: `HatimView` ve `HatimGroupView`. Izgarada dokunma okundu işareti koymaya devam eder (HT-FR-010); okuma `ReadingCard` kartından açılır.
- Arapça yazı tipi Amiri Quran 1.003, lisansıyla birlikte uygulamadadır. Tenvin eşlemesi Tanzil Uthmani metniyle karşılaştırıldı: 8.893 tenvinin türü 6.236 ayette aynı.

## Riskler
- Yanlış ayet göstermek en ağır hatadır: ayet sayısı ve özet üç yerde (panel, API, uygulama) denetlenir.
- Vakıf işaretleri ve tenvinler iki platformda da gerçek cihazda denetlenir.
