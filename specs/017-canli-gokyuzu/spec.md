# Canlı gökyüzü katmanı (#208)

**GK-FR-001.** Vakitler ekranında atmosfer zemininin üstünde, içeriğin altında dekoratif bir gökyüzü katmanı görünür. Diğer sekmeler değişmez; konum seçilmemişse katman çizilmez.

**GK-FR-002.** Gökyüzü içinde bulunulan vakit aralığını izler (hava durumu verisi, ağ ve konum kullanılmaz):

| Aralık | Evre | Görünüm |
|---|---|---|
| Yatsı → İmsak | gece | seyrek yıldızlar (bir kısmı yavaşça parıldar), ince bulut |
| İmsak → Güneş | tan | solan yıldızlar, ufukta pembe/turuncu ışıma |
| Güneş → İkindi | gündüz | açık gök, birkaç yumuşak beyaz bulut |
| İkindi → Akşam | ikindi | sıcak tonlu bulutlar |
| Akşam → Yatsı | gün batımı | ufukta ışıma, ilk yıldızlar |

**GK-FR-003.** Vakit değişince katmanlar yumuşak geçişle değişir.

**GK-NFR-001.** Hareketi Azalt ya da Düşük Güç modu açıkken görünüm durağandır. Uygulama etkin değilken veya ekran görünmüyorken (başka sekme, üstte başka sayfa) animasyon çalışmaz. Kare hızı en çok 12 fps.

**GK-NFR-002.** Yıldız ve bulut yerleşimi sabit tohumdan üretilir; her açılışta aynıdır. Görsel varlık eklenmez.

**GK-NFR-003.** Katman altındayken birincil ve ikincil metin kontrastı her palette en az 4,5:1 kalır.

**Kapsam dışı.** Gerçek hava durumu, yağmur/kar, diğer sekmeler.
