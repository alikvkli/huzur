# Spec 009: Namaz ve kaza takibi

Issue: #32 · Görsel dil: `specs/002-ui-redesign` · İlgili: #39 (ilmi inceleme)

## Neden
Kullanıcı günün namazlarını kılıp kılmadığını ve geçmişten kalan kaza borcunu kâğıtta ya da ayrı bir uygulamada tutuyor. Huzur zaten günün vakitlerini gösteriyor; aynı satırda "kıldım" işareti koymak en kısa yoldur. Kaza borcu kullanıcının kendi girdiği sayılarla tutulur ve kaza kıldıkça azalır. Basit bir istatistik kullanıcının kendini görmesini sağlar. Her şey yalnızca cihazda kalır; özellik varsayılan olarak kapalıdır.

## Terimler
- **Vakit namazı**: Günün beş farz namazı: Sabah, Öğle, İkindi, Akşam, Yatsı. `Prayer` enum'undaki `imsak` vakti Sabah namazına karşılık gelir; `gunes` bir namaz değildir ve işaretlenmez.
- **Kılındı işareti**: Kullanıcının belirli bir yerel gün ve vakit için "kıldım" demesi. Vaktinde/kaza ayrımı yapılmaz (Açık soru 3).
- **Kaza borcu**: Her vakit namazı (ve Açık soru 1'e göre vitir) için kullanıcının girdiği sayı. Kaza kılındıkça 1 azalır.
- **Gün**: Kullanıcının seçili konumunun saat dilimine göre yerel takvim günü.

## Kullanıcı senaryoları
1. **Ayşe, öğle namazı.** Namazdan sonra uygulamayı açıyor; ana ekrandaki Öğle satırının yanındaki işarete dokunuyor. İşaret dolu görünüyor.
2. **Mehmet, unuttu.** Dün akşamki namazı işaretlemeyi unutmuş. Takip sayfasında dünü seçip Akşam'ı işaretliyor.
3. **Zeynep, kaza borcu.** Yıllar önce kılmadığı namazları tahmin ediyor; her vakit için sayı giriyor (Sabah 400, Öğle 400…). Her kaza kıldığında ilgili satırda "−1"e dokunuyor ve kalan sayıyı görüyor.
4. **Ali, istatistik.** Son 30 günde her vaktin kaç gün kılındığını görüyor ("Sabah 21/30").
5. **Selin, kullanmıyor.** Özelliği Ayarlar'dan kapatıyor; ana ekranında hiçbir işaret görmüyor.

## Gereksinimler

### Açma / kapama
- **NT-FR-001** Ayarlar'da "Namaz takibi" anahtarı vardır, ilk kurulumda **açık** gelir (takip başlangıcı kurulum günü; #209). Kullanıcının kapatma tercihi korunur. Kapalıyken ana ekranda işaret ve takip girişi görünmez; kayıtlı veri silinmez.
- **NT-FR-002** "Tüm takip verisini sil" eylemi (onaylı) işaretleri ve kaza sayılarını siler.

### Kılındı işareti
- **NT-FR-010** Özellik açıkken ana ekrandaki vakit listesinde beş vakit satırında işaret alanı görünür; dokunmak işareti açar/kapatır. Güneş satırında işaret yoktur.
- **NT-FR-011** Henüz vakti girmemiş namaz işaretlenemez (işaret alanı pasif). Vakti çıkmış ya da süren namaz işaretlenebilir.
- **NT-FR-012** Takip sayfasında geçmiş günler (son 30 gün; bugün dahil) seçilip işaretlenebilir/işaret kaldırılabilir. Gelecek günler seçilemez.
- **NT-FR-013** İşaretler cihazda kalıcıdır; konum/saat dilimi değişse de gün anahtarı (yerel `yyyy-MM-dd`) korunur.
- **NT-FR-014** İşaretlenmemiş geçmiş vakitler kaza borcuna **otomatik eklenmez** (Açık soru 2).

### Kaza borcu
- **NT-FR-020** Kullanıcı her vakit için kaza sayısını elle girer (0…99999). Toplam ayrıca gösterilir.
- **NT-FR-021** Her vakit satırında "1 kaza kıldım" eylemi borcu 1 azaltır; 0'ın altına inmez. Yanlış dokunuş için geri al (+1) vardır.
- **NT-FR-022** Kaza sayısı sonradan düzeltilebilir (elle yeni değer girilir).
- **NT-FR-023** Uygulama kaza miktarını kendi hesaplamaz (ör. buluğ yaşından itibaren gün hesabı yok); hesap yardımı Açık soru 1'e bağlıdır.

### İstatistik
- **NT-FR-030** Takip sayfasında son 7 ve son 30 gün için vakit başına kılınan gün sayısı ("Sabah 21/30") ve toplam oran gösterilir. Takip açıldığı günden öncesi paydaya katılmaz.
- **NT-FR-031** Kaza bölümünde toplam kalan borç ve bu ay kılınan kaza sayısı gösterilir.
- **NT-FR-032** Grafik, seri (streak), rozet, karşılaştırma yoktur; sade sayılar ve satırlar.

### Kalite
- **NT-NFR-001** Ağ erişimi, yeni izin ya da SDK yoktur. Veri yalnızca App Group `UserDefaults`'ta tutulur; iCloud senkronu yoktur (Anayasa I). Bu veri anonim metriğe de dahil edilmez.
- **NT-NFR-002** VoiceOver: işaret "Öğle, kılındı / kılınmadı" olarak okunur ve düğme olarak davranır; kaza satırları "Sabah, 400 kaza kaldı". Dynamic Type AX5, koyu mod desteklenir.
- **NT-NFR-003** Saklanan veri sınırlıdır: en fazla son 400 günün işaretleri tutulur, daha eskisi silinir (istatistik 30 gündür).
- **NT-NFR-004** Metinler String Catalog'dadır.

## Arayüz (içerik ve akış)
> Görsel taslak orkestratör tarafından hazırlanıp kullanıcı onayına sunulacak. Mevcut dil: sade satır düzeni; kart, rozet, gradyan yok.

- **Ana ekran vakit listesi**: özellik açıkken her vakit satırının sonunda işaret alanı. Listenin altında "Namaz takibi" satırı → takip sayfası.
- **Takip sayfası**:
  1. Gün seçici (bugün ve geriye doğru günler) + o günün beş vakti, her birinde işaret.
  2. "Son 7 gün / Son 30 gün" seçimi ve vakit başına "x/y" satırları.
  3. "Kaza borcu" satırı → kaza sayfası.
- **Kaza sayfası**: vakit başına "Sabah — 400" satırı; satırda "1 kaza kıldım" eylemi, dokununca sayı düzenleme. Üstte toplam. Altta geri al.
- **Ayarlar › Namaz takibi**: aç/kapa, tüm veriyi sil (onaylı).

## Kabul kriterleri
- **AC-1** Özellik kapalıyken ana ekranda işaret görünmez; açınca görünür; kapatıp açınca önceki işaretler durur (NT-FR-001).
- **AC-2** Vakti girmemiş Yatsı işaretlenemez; Öğle vakti girdikten sonra işaretlenebilir (NT-FR-011).
- **AC-3** Saat dilimi değiştirildiğinde (İstanbul → Berlin) dünkü işaretler aynı günde kalır (NT-FR-013).
- **AC-4** Kaza 0 iken "1 kaza kıldım" etkisizdir; geri al 1 artırır (NT-FR-021).
- **AC-5** 30 gün istatistiği, takip 10 gün önce açıldıysa paydada 10 kullanır (NT-FR-030).
- **AC-6** 401. günden eski işaretler yüklemede atılır (NT-NFR-003).
- **AC-7** Kod taramasında yeni ağ çağrısı, izin, SDK, metrik sayacı yoktur (NT-NFR-001).

## Kapsam dışı
- Kaza orucu ve Ramazan oruç günleri (spec 019).
- Sünnet/nafile namazlar, cuma/bayram/teravih takibi.
- Otomatik kaza hesaplama, buluğ yaşı/hayız gibi fıkhi hesaplar (Açık soru 1).
- Hatırlatma/"namazını işaretle" bildirimleri.
- Widget'tan işaretleme, Live Activity entegrasyonu (bu sürümde yok; Açık soru 5).
- Grafik, seri, rozet, oyunlaştırma, paylaşım, sıralama tablosu.
- iCloud senkronu, hesap, dışa/içe aktarma.

## Açık sorular
1. **İlmi inceleme gerekli:** Kaza borcunda vitir (vacip) ayrı satır olarak tutulmalı mı? Uygulama bir "kaza hesaplama yardımcısı" (ör. tarih aralığından gün sayısı) sunmalı mı, sunarsa hangi kurallarla (buluğ, kadınlar için özel haller)? Öneri: yardımcı yok, yalnızca elle giriş.
2. **İlmi inceleme gerekli:** İşaretlenmemiş geçmiş vakitler kullanıcıya kaza olarak önerilmeli mi? Öneri: hayır; kullanıcı unutmuş olabilir, hüküm verilmez.
3. **İlmi inceleme gerekli:** "Vaktinde kılındı" ile "kaza olarak kılındı" ayrımı ve vaktin bitişi (ör. Yatsı'nın son vakti, İmsak'a kadar mı) gösterilmeli mi? Öneri: ayrım yok, tek işaret.
4. Ana ekrandaki işaret alanı vakit satırının içinde mi, yoksa yalnızca takip sayfasında mı olsun? Görsel taslakla karara bağlanır.
5. ~~Widget'tan işaretleme~~ **Karar (2026-12-08):** bu sürümde yok; gerekirse ayrı issue.
6. ~~İşaretlenebilir aralık~~ **Karar (2026-12-08):** son 30 gün (NT-FR-012).
