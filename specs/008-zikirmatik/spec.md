# Spec 008: Zikirmatik

Issue: #31 · Görsel dil: `specs/002-ui-redesign` · İlgili: #39 (ilmi inceleme)

## Neden
Kullanıcı tesbihatı ya da gün içindeki zikrini saymak için ayrı bir zikirmatik uygulaması (çoğu reklamlı) ya da fiziksel tesbih kullanıyor. Huzur'a reklamsız, sade, tek dokunuşla sayan bir sayaç eklenir. Ekrana bakmadan sayabilmek için her dokunuşta haptik, hedefe ulaşınca belirgin bir haptik verilir. Sayaç ana ekran / kilit ekranı widget'ından da artırılabilir. Veri yalnızca cihazdadır.

## Terimler
- **Zikir**: Adı ve isteğe bağlı hedef sayısı olan bir sayaç (ör. "Sübhânallah · 33").
- **Sayım**: Zikrin o anki değeri. Kullanıcı sıfırlayana kadar korunur.
- **Hedef**: Ulaşıldığında haptik + görsel işaret verilen sayı. Hedef yoksa sayaç sınırsızdır.
- **Tur**: Hedefe her ulaşmada sayım sıfırdan devam eder ve tur sayısı bir artar (Karar: Açık soru 3).

## Kullanıcı senaryoları
1. **Ayşe, namaz sonrası tesbihat.** Ana ekrandan Zikirmatik'i açıyor, ekranın herhangi bir yerine dokunarak sayıyor. 33'e gelince telefon belirgin titriyor; bakmadan bir sonraki zikre geçiyor.
2. **Mehmet, yolda.** Telefonu cebinde, kilit ekranı widget'ına dokunarak sayıyor. Uygulamayı açınca aynı sayıyı görüyor.
3. **Zeynep, kendi zikri.** "Estağfirullah" adıyla 100 hedefli yeni bir zikir ekliyor; ertesi gün kaldığı yerden devam ediyor.
4. **Ali, yanlış dokunuş.** Fazladan saydığını fark ediyor, "geri al" ile bir azaltıyor.

## Gereksinimler

### Sayaç
- **ZK-FR-001** Sayaç ekranında ekranın büyük bölümü dokunma alanıdır; her dokunuş sayımı 1 artırır. Ses yoktur.
- **ZK-FR-002** "Bir azalt" (geri al) eylemi vardır; sayım 0'ın altına inmez.
- **ZK-FR-003** "Sıfırla" eylemi onay ister (yanlışlıkla silmeyi önler).
- **ZK-FR-004** Sayım her artışta kalıcı olarak kaydedilir; uygulama kapanınca/yeniden açılınca kaybolmaz.
- **ZK-FR-005** Ekran açıkken sayaç ekranında ekran kararması engellenir (`isIdleTimerDisabled`), ekrandan çıkınca eski haline döner.

### Haptik
- **ZK-FR-010** Her artışta hafif haptik verilir.
- **ZK-FR-011** Hedefe ulaşıldığında ayırt edilebilir, daha güçlü bir haptik verilir.
- **ZK-FR-012** Haptik Ayarlar'dan kapatılabilir (varsayılan açık). Cihazın sistem haptik ayarı kapalıysa sistem davranışı geçerlidir.

### Zikir listesi ve hedef
- **ZK-FR-020** Uygulama gömülü bir başlangıç listesiyle gelir (ör. Sübhânallah, Elhamdülillah, Allahu ekber, Lâ ilâhe illallah, Estağfirullah). Liste ve varsayılan hedefler **ilmi inceleme sonrası** `reviewed: true` olarak girer (Anayasa III; Açık soru 1).
- **ZK-FR-021** Kullanıcı kendi zikrini ekleyebilir: ad (zorunlu, en fazla 40 karakter) ve hedef (isteğe bağlı, 1–9999).
- **ZK-FR-022** Kullanıcı zikrin adını/hedefini düzenleyebilir, silebilir ve sırasını değiştirebilir. Panel kataloğu senkronlandığında panel zikirleri güncel ad, hedef ve sırayı alır, sayımları korunur. Kullanıcının sildiği panel zikirleri gizli kalır. "Varsayılanları geri yükle" ile gizlilik kaldırılır.
- **ZK-FR-023** Seçili (son kullanılan) zikir hatırlanır; sayaç ekranı onunla açılır.
- **ZK-FR-024** Hedefe ulaşıldığında sayım sıfırdan devam eder ve tur sayısı 1 artar; hedef anında güçlü haptik verilir (ZK-FR-011). Otomatik sonraki zikre geçiş yoktur.

### Widget
- **ZK-FR-030** Seçili zikri gösteren widget: ad, sayım, varsa hedef ("12 / 33"). Aileler: `systemSmall`, `accessoryCircular`, `accessoryRectangular`.
- **ZK-FR-031** Widget'a dokunmak sayımı 1 artırır (etkileşimli widget, App Intent). Uygulama açılmaz.
- **ZK-FR-032** Uygulama ve widget aynı veriyi görür (App Group). Uygulamada yapılan değişiklik widget'ı yeniler; widget'ta yapılan artış uygulama ön plana geldiğinde görünür.
- **ZK-FR-033** Widget'tan haptik verilemez (iOS sınırı); bu durum Ayarlar'da açıklanmaz, beklenti spec'te not edilir.

### Giriş noktası
- **ZK-FR-040** Ana ekrandan tek dokunuşla ulaşılır (Kıble ile aynı yaklaşım: ana ekrandaki bir satır/eylem → sayfa). Yeri görsel taslakla belirlenir.
- **ZK-FR-041** Ayarlar'da "Zikirmatik" satırı: haptik aç/kapa, varsayılanları geri yükle.
- **ZK-FR-042** Zikirmatik uzak bayrakla (`config.flags.dhikr`, gömülü varsayılan `true`) gizlenebilir; bayrak kapalıyken ana ekran girişi, Ayarlar satırı ve widget içeriği görünmez, kayıtlı sayımlar silinmez (Kıble ile aynı yaklaşım, RC-FR-030). Anonim metrik sayacı eklenmez.

### Kalite
- **ZK-NFR-001** Ağ erişimi, yeni izin ya da SDK yoktur. Veri yalnızca App Group `UserDefaults`'ta tutulur; iCloud yedeği/senkronu yoktur (Anayasa I).
- **ZK-NFR-002** VoiceOver: dokunma alanı "Say" eylemi olarak okunur, sayım ve hedef sesli okunur; hedefe ulaşma duyurulur. Dynamic Type AX5'e kadar sayı ekrana sığar. Koyu mod desteklenir.
- **ZK-NFR-003** Bir dokunuştan kayda kadar < 16 ms ana iş parçacığı işi (art arda hızlı dokunuşlarda sayım kaybı yok).
- **ZK-NFR-004** Metinler String Catalog'dadır.

## Arayüz (içerik ve akış)
> Görsel taslak orkestratör tarafından hazırlanıp kullanıcı onayına sunulacak. Mevcut dil: sade satır düzeni; kart, rozet, gradyan yok.

- **Sayaç sayfası**: üstte zikir adı (dokununca zikir listesi açılır), ortada büyük sayım, altında hedef ve tur ("33 · 2. tur"). Altta iki küçük eylem: "Bir azalt", "Sıfırla". Sayfanın geri kalanı dokunma alanı.
- **Zikir listesi**: satırlar "Ad — hedef" ve o anki sayım. Satıra dokununca seçilir ve sayaca dönülür. "Yeni zikir" satırı; düzenle modunda silme/sıralama.
- **Zikir düzenleme**: Ad alanı, hedef (Yok / sayı). Kaydet.
- **Ayarlar › Zikirmatik**: Haptik (aç/kapa), Varsayılanları geri yükle (onaylı).

## Kabul kriterleri
- **AC-1** 100 hızlı dokunuştan sonra sayım 100'dür; uygulama kapatılıp açılınca 100'dür (ZK-FR-001, 004, NFR-003).
- **AC-2** Hedef 33 iken 33. dokunuşta hedef haptiği tetiklenir, sayım 0'a, tur 1'e geçer (ZK-FR-011, 024).
- **AC-3** "Bir azalt" 0'da etkisizdir; "Sıfırla" onaysız uygulanmaz (ZK-FR-002, 003).
- **AC-4** Widget'a dokunmak, uygulama açılmadan sayımı artırır; uygulamaya dönünce aynı değer görünür (ZK-FR-031, 032).
- **AC-5** `reviewed: false` gömülü zikir listede görünmez (ZK-FR-020).
- **AC-6** Kod taramasında yeni ağ çağrısı, izin ya da SDK yoktur (ZK-NFR-001).

## Kapsam dışı
- Sesli sayım, ses efekti, titreşim desenleri seçimi.
- Geçmiş/istatistik (gün gün kaç zikir çekildi), seri (streak), rozet, oyunlaştırma.
- Sosyal paylaşım, grup/hatim zikri, sıralama tablosu.
- iCloud senkronu, hesap, Apple Watch uygulaması.
- Zikir hatırlatma bildirimleri.
- Arapça metin/okunuş/anlam gösterimi (ayrı içerik işi; Açık soru 2).

## Açık sorular
1. **İlmi inceleme gerekli:** Gömülü zikir listesi hangi zikirlerden oluşmalı ve varsayılan hedefler (ör. 33/33/33/1 namaz sonrası tesbihat, 100 istiğfar) ne olmalı? Kaynak künyeleri (#39'a eklenecek).
2. **İlmi inceleme gerekli:** Zikir adlarının yazımı (ör. "Sübhânallah" / "Sübhanallah") ve Arapça asıl metin ile anlam gösterilecek mi?
3. ~~Hedefe ulaşınca davranış~~ **Karar (2026-12-08):** sıfırla + tur say (ZK-FR-024).
4. Giriş noktası: ana ekranda satır mı, Kıble ile birlikte bir eylem alanı mı? Görsel taslakla karara bağlanır.
5. ~~Uzak bayrak~~ **Karar (2026-12-08):** evet, `config.flags.dhikr` (ZK-FR-042).
6. ~~Anonim metrik sayacı~~ **Karar (2026-12-08):** hayır.
