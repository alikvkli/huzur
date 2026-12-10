# Spec 013: Zikirmatik v2

**Issues** [#142](https://github.com/alikvkli/huzur/issues/142), [#143](https://github.com/alikvkli/huzur/issues/143)
**Tasarım** [Onaylı Roadmap 2 taslağı](../../docs/design/roadmap2-mockup.html#v-dhikr)

## Neden

Mevcut ekran sabit Öğle rengi, ortalanmış sayaç ve vurgu renkli eylemler kullanıyor. Hedefin ilerlemesini göstermiyor ve titreşim ayarına sayım sırasında erişilemiyor.

## Gereksinimler

- **ZK2-FR-001** Ana sayfanın vakte ve sistem görünümüne göre değişen atmosferini, mürekkep renklerini ve `HuzurFont` ölçeğini kullan.
- **ZK2-FR-002** Etiketi, zikir adını ve ince sayacı sola hizala. Hedef varsa ince ilerleme çizgisi, kalan sayım ve tamamlanan tur bilgisi göster.
- **ZK2-FR-003** Alt sayma alanına tek dokunuşta bir ekle. Sayım ve hedef haptiklerini mevcut titreşim tercihine bağla.
- **ZK2-FR-004** Sayma alanının altında Bir azalt, Titreşim ve Sıfırla eylemlerini göster. Titreşim tercihini sakla ve sıfırlamadan önce onay iste.
- **ZK2-FR-005** Sekme kökündeki sistem araç çubuğundan veya zikir adından Zikirlerim listesini aç. Seçim, ekleme, düzenleme, silme ve sıralama akışlarını koru.
- **ZK2-FR-006** Sayaç eyleminin değerinde sayım, hedef ve tamamlanan turu VoiceOver'a sun. Büyük metinde içeriğin ve kontrollerin tamamını erişilebilir tut.

## Kabul kriterleri

- İmsak, Akşam ve Yatsı koyu görünür. Gündüz atmosferi sistemin açık ve koyu görünümüne uyar. (001)
- Hedefli zikirde ilerleme ve kalan sayım güncellenir. Hedef tamamlandığında sayaç sıfıra döner, çizgi dolu görünür ve tamamlanan tur artar. Hedefsiz zikirde çizgi gösterilmez. (002, 003)
- Alt alan tek elle sayılabilir. Titreşim tercihi yeniden açıldığında korunur. Sıfırlama yalnızca onaydan sonra gerçekleşir. (003, 004)
- Zikirlerim ve düzenleme ekranları inset gruplu listeler kullanır. Zikir seçimi sayaca döner. (005)
- VoiceOver sayımı ve hedefi okur. Büyük yazıda kontrol etiketleri ve form alanlarına erişilebilir. (006)
