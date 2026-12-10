# Spec 012 · Alt gezinme

Issue #140 ve #141 · [Onaylı taslak](../../docs/design/roadmap2-mockup.html)

## Neden

Vakitler ekranının üst barını sadeleştirip ana ekranlara tek dokunuşla erişim sağlamak.

## Kullanıcı senaryoları

- Kullanıcı Vakitler ve Zikirmatik arasında geçer. Tebrikler açıldığında aynı çubuktan erişir.
- Kullanıcı günün ayetini paylaşır, favorisine ekler ve aynı bölümden Favoriler listesini açar.
- Kullanıcı bir vakit widget’ına, bildirime veya Canlı Etkinliğe dokunduğunda Vakitler açılır.

## Gereksinimler

- **NV-FR-010** Sistem sekmeleri Vakitler, Tebrikler, Zikirmatik sırasındadır. Tebrikler yalnızca `greetings` açıkken görünür ve “Tebrikler yakında” yer tutucusunu açar. Zikirmatik yalnızca `dhikr` açıkken görünür ve mevcut sayacı içerir.
- **NV-FR-011** Tek sekme Vakitler olduğunda çubuk gizlenir. Seçim sahne başına hatırlanır. Seçili sekme kapanırsa Vakitler açılır.
- **NV-FR-012** iOS 26’da sistem çubuğu aşağı kaydırınca küçülür. Tebrikler seçiliyken açık kalır. Cam düğmeler eski sürümlerde ince materyal kullanır.
- **NV-FR-020** Vakitler’in üst barında solda şehir seçici, sağda Kıble ve Ayarlar bulunur. Kıble mevcut bayrağa bağlıdır.
- **NV-FR-021** Favoriler bağlantısı günün ayeti başlığındadır. Metin ve görsel paylaşımı ile favori eylemi en az 44 pt’lik simge düğmeleridir. Ekran okuyucu eylemi ve kaynağı söyler.
- **NV-FR-030** Vakitler widget’ları, uygulama bildirimleri ve Canlı Etkinlik açılışta veya uygulama çalışırken Vakitler’i seçer. Zikirmatik widget’ından uygulama açılırsa Zikirmatik seçilir. Widget üzerindeki sayma düğmesi uygulamayı açmadan çalışır.

## Kapsam dışı

Tebrikler içerik ekranı ve Zikirmatik’in yeniden tasarımı.
