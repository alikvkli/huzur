# Spec 012 · Alt gezinme

Issue #140 ve #141 · [Onaylı taslak](../../docs/design/roadmap2-mockup.html)

## Neden

Vakitler ekranının üst barını sadeleştirip ana ekranlara tek dokunuşla erişim sağlamak.

## Kullanıcı senaryoları

- Kullanıcı Vakitler, Keşfet, Zikirmatik ve Ayarlar arasında alt çubuktan geçer.
- Kullanıcı günün ayetini paylaşır, favorisine ekler ve aynı bölümden Favoriler listesini açar.
- Kullanıcı bir vakit widget’ına, bildirime veya Canlı Etkinliğe dokunduğunda Vakitler açılır.

## Gereksinimler

> Spec 021 (#227), Zikirmatik sekmesinin yerine İbadet sekmesini koyar; NV-FR-010 ve NV-FR-030'un Zikirmatik kısımları orada güncellenir.

- **NV-FR-010** Sistem sekmeleri Vakitler, Keşfet, Zikirmatik ve Ayarlar sırasındadır. Keşfet yalnızca `greetings` açıkken görünür ve tebrik akışını açar. Zikirmatik yalnızca `dhikr` açıkken görünür ve mevcut sayacı içerir. Ayarlar kendi gezinme yığınına sahiptir (#155).
- **NV-FR-011** Vakitler ve Ayarlar her zaman görünür. Seçim sahne başına hatırlanır. Seçili sekme kapanırsa Vakitler açılır.
- **NV-FR-012** iOS 26 ve sonrasında sistem çubuğu hiçbir sekmede kaydırmayla küçülmez (#156). Cam düğmeler eski sürümlerde ince materyal kullanır.
- **NV-FR-020** Vakitler’in üst barında solda şehir seçici, sağda Kıble bulunur. Kıble mevcut bayrağa bağlıdır.
- **NV-FR-021** Favoriler bağlantısı günün ayeti başlığındadır. Metin ve görsel paylaşımı ile favori eylemi en az 44 pt’lik simge düğmeleridir. Ekran okuyucu eylemi ve kaynağı söyler.
- **NV-FR-030** Vakitler widget’ları, uygulama bildirimleri ve Canlı Etkinlik açılışta veya uygulama çalışırken Vakitler’i seçer. Zikirmatik widget’ından uygulama açılırsa Zikirmatik seçilir. Widget üzerindeki sayma düğmesi uygulamayı açmadan çalışır.

## Kapsam dışı

Tebrikler içerik ekranı ve Zikirmatik’in yeniden tasarımı.
