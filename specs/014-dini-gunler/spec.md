# Spec 014: Dini günler takvimi

Durum: taslak (onay bekliyor) · Taslak tasarım: `docs/design/dini-gunler-mockup.html` · Sözleşme: `docs/platform/contract.md` §10

## Neden
Kullanıcı kandil, bayram, arife ve Aşure gibi günleri ayrı bir takvimden ya da haberlerden öğreniyor. Huzur bunları vakitlerin yanında, Türkiye'de kabul gören tarihlerle (Diyanet takvimi) gösterir ve günü gelince bir kez hatırlatır. Tarihler panelden girilir. Uygulama hesaplamaz, çünkü hicri ay başları ilan edilir ve hesapla birebir tutmaz.

## Terimler
- **Dini gün**: Adı ve miladi tarihi olan tek bir gün ya da gece. Türü `kandil` | `bayram` | `gun` olabilir.
- **Kandil tarihi**: Akşamı kandil gecesi olan miladi gündür. Diyanet takviminde de böyle yazılır.
- **Hicri tarih**: Bugünün hicri karşılığı. Cihazda Ümmü'l-Kurâ takvimiyle hesaplanır, panelden verilen gün kaydırmasıyla (−2…+2) düzeltilir.

## Kullanıcı senaryoları
1. **Ayşe, perşembe sabahı.** Vakitler ekranında tarih satırının altında "Bu gece Regaip Kandili" yazısını görür.
2. **Mehmet, plan yapıyor.** Tarih satırına dokunur, Dini günler ekranında Kurban Bayramı'nın hangi güne denk geldiğine ve kaç gün kaldığına bakar.
3. **Zeynep, kandil günü.** Sabah 09.00'da "Bu gece Miraç Kandili" bildirimi gelir. Bildirimi açınca Dini günler ekranı açılır.

## Gereksinimler

### Vakitler ekranı
- **DG-FR-001** Vakit listesinin üstündeki tarih satırı hicri tarihi de gösterir: "10 Aralık Perşembe · 1 Recep 1448". Satıra dokununca Dini günler ekranı açılır.
- **DG-FR-002** En yakın dini gün 14 gün içindeyse tarih satırının altında tek satır görünür:
  - Gününde: "Bugün Aşure Günü", kandilde "Bu gece Regaip Kandili".
  - Bir gün kala: "Yarın …".
  - Daha önce: "Berat Kandili · 5 gün sonra".
  - Satır, tarih satırıyla aynı dokunma alanındadır.
- **DG-FR-003** Bayram gibi birden çok gün süren kayıtlarda satır ilk günden son güne kadar "Ramazan Bayramı · 2. gün" biçiminde görünür.

### Dini günler ekranı
- **DG-FR-010** Büyük başlık "Dini günler". Altında bugünün hicri tarihi yazar.
- **DG-FR-011** Liste bugünden başlayıp 12 ay ileriye gider ve aylara göre gruplanır. Her satırda:
  - solda gün numarası ve haftanın günü,
  - ortada ad ile hicri tarih,
  - sağda kalan gün ("Bugün", "Yarın", "12 gün").
- **DG-FR-012** Bugüne ve 7 gün içine denk gelen satırlar vurgulanır, diğerleri sade kalır. Geçmiş günler gösterilmez.
- **DG-FR-013** Ramazan başlangıcı, Kadir Gecesi, Arife ve Ramazan Bayramı `ramadan` paketinden gelir ve aynı listeye karışır. `days` paketinde aynı tarihte aynı ad varsa tek satır gösterilir.
- **DG-FR-014** Gününde ya da 3 gün içinde olan bir gün için, Tebrikler açıksa ve o günün kategorisinde görünür tebrik varsa, satırın altında "Tebrik gönder" bağlantısı çıkar. Bağlantı Keşfet'i o kategoriyle açar.
- **DG-FR-015** Satırın kendisine dokunmanın bir etkisi yoktur. Ayrı detay ekranı yoktur.
- **DG-FR-016** Liste boşsa ekranda yalnızca şu cümle yazar: "Yaklaşan dini gün bilgisi henüz yok."

### Bildirim
- **DG-FR-020** Ayarlar > Bildirimler altında "Dini günler" anahtarı bulunur ve varsayılan olarak açıktır.
- **DG-FR-021** Her dini gün için o gün saat 09.00'da yerel bildirim gönderilir. Metinler: kandilde "Bu gece {ad}. Hayırlı kandiller.", bayramda "{ad} mübarek olsun.", diğer günlerde "Bugün {ad}." Metinler `copy` paketinden düzenlenir.
- **DG-FR-022** En fazla 3 yaklaşan gün için bildirim kurulur. Namaz bildirimlerinin bütçesi (64 sınırı) korunur ve öncelik namaz bildirimlerindedir.
- **DG-FR-023** Bildirime dokununca Dini günler ekranı açılır.

### Veri
- **DG-FR-030** Yeni `days` paketi isteğe bağlıdır. Yoksa ya da indirilemezse ilk açılış beklemez; ekran yalnızca `ramadan` kayıtlarıyla çalışır.
- **DG-FR-031** `config` bayrağı `religiousDays` kapalıysa:
  - tarih satırındaki hicri tarih ve yaklaşan gün satırı gizlenir,
  - ekrana giriş kapanır,
  - bildirimler iptal edilir.
  - Bayrak eksikse kapalı sayılır.
- **DG-FR-032** Hicri gün kaydırması `calc.defaults.hijriOffset` alanından okunur (tam sayı, −2…+2, eksikse 0).

### Panel
- **DG-FR-040** Kenar çubuğuna "Dini günler" sayfası eklenir. Tablonun sütunları: Ad, Tür, Tarih, Bitiş (isteğe bağlı), Tebrik kategorisi (isteğe bağlı). Kayıtlar eklenir, düzenlenir ve silinir. Kaydetmek yayınlamaktır (§8.1).
- **DG-FR-041** Ramazan günleri bu sayfada gösterilmez. Tablonun altında şu not yazar: "Ramazan başlangıcı, Kadir Gecesi ve Ramazan Bayramı Ramazan sayfasından gelir."
- **DG-FR-042** Ayarlar sayfasındaki hesap varsayılanlarına "Hicri takvim düzeltmesi" (−2…+2 gün) eklenir.
- **DG-FR-043** Tohum verisi olarak 1448 ve 1449 hicri yıllarının Diyanet tarihleri girilir. Ramazan dışındaki günler: Üç Ayların Başlangıcı, Regaip, Miraç, Berat, Kurban Bayramı Arifesi, Kurban Bayramı, Hicri Yılbaşı, Aşure, Mevlid. Tarihler Diyanet'in yayımladığı takvimle çift kontrol edilir (bkz. içerik kuralı).

## Kapsam dışı
Widget, Live Activity, takvim uygulamasına aktarma, geçmiş yıllar ve gün açıklama metinleri.

## Kabul
- `swift test`: `days` paketinin çözümlenmesi, ramadan kayıtlarıyla birleştirme ve tekilleştirme, "kalan gün" metinleri, hicri kaydırma ve bildirim bütçesi testleri geçer.
- UI testleri:
  - Tarih satırına dokununca ekran açılır.
  - Bayrak kapalıyken giriş görünmez.
  - Boş durum cümlesi görünür.
- Panelde kayıt eklendikten sonra en geç 5 sn içinde manifestte yeni `days` sürümü görünür.
