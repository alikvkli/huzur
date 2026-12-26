# Spec 019: Kaza orucu takibi ve Ramazan oruç günleri

Issue: [#224](https://github.com/alikvkli/huzur/issues/224) · Temel: `specs/009-namaz-takibi`, `specs/004-ramazan` · İlmi inceleme: #39

## Neden
Kullanıcı kaza orucu borcunu aklında ya da kâğıtta tutuyor. Vakit kaza namazlarını zaten sayıyor; oruç için aynı kolaylık yok. Borç çoğunlukla Ramazan'da oluştuğu için, o gün işaretlemek yıllar sonra tahmin etmekten kolaydır.

## Terimler
- **Kaza orucu borcu**: Kullanıcının tutacağı kaza orucu sayısı. Tek sayıdır, yıllara bölünmez.
- **Oruç işareti**: Bir Ramazan günü için "Tuttum" ya da "Tutmadım". İşaretsiz gün üçüncü durumdur ve hiçbir anlam yüklenmez.
- **Borca bağlı gün**: Kullanıcının "Tutmadım" deyip kaza borcuna eklemeyi onayladığı gün.
- **Gün**: Seçili konumun saat dilimindeki takvim günü.

## Kullanıcı senaryoları
1. **Zeynep, eski borç.** 23 kaza orucu var. Sayıyı giriyor; her oruçtan sonra "1 kaza orucu tuttum"a dokunuyor.
2. **Elif, Ramazan.** 12. günü tutmadı. "Tutmadım"ı seçiyor, uygulama kaza borcuna eklemek isteyip istemediğini soruyor. Neden sorulmuyor.
3. **Hasan, fidye.** Oruç tutamıyor ve kazası yok. Günleri işaretliyor, soruya "Şimdi değil" diyor; borcu değişmiyor.
4. **Mert, yanlış dokunuş.** Tuttuğu güne "Tutmadım" deyip borca ekledi. İşareti "Tuttum" yapınca eklenen 1 geri düşüyor.
5. **Selin, Ramazan yaklaşırken.** Hatırlatmayı açtı; Ramazan'a 30 gün kala bir bildirim alıyor.
6. **Can, yalnızca oruç.** Namaz takibi kapalı, oruç takibi açık.

## Gereksinimler

### Açma, kapama ve silme
- **KO-FR-001** Ayarlar'da "Oruç takibi" anahtarı vardır ve varsayılan açıktır. Namaz takibinden bağımsızdır. Kapatınca girişler ve hatırlatma kalkar, kayıt silinmez.
- **KO-FR-002** "Oruç verisini sil" (onaylı) borcu, yıllık sayaçları ve işaretleri siler; açık/kapalı tercihi kalır. Namaz verisine dokunmaz. Namaz takibindeki silme de oruç verisine dokunmaz.
- **KO-FR-003** Panel bayrağı `flags.tracking` kapalıysa özellik görünmez ve bildirimi kurulmaz. Yeni bayrak eklenmez.

### Kaza orucu borcu
- **KO-FR-010** Kullanıcı borcu elle girer ve düzeltir (0…9999).
- **KO-FR-011** "1 kaza orucu tuttum" borcu 1 azaltır, 0'ın altına inmez. Hemen ardından en az 10 saniye "Geri al" sunulur (VoiceOver açıkken kendiliğinden kalkmaz); bu sürede art arda yapılan dokunuşların hepsini geri alır. Borç 0 iken düğme görünmez: hiç kayıt yoksa yerine "Kaza sayısını gir", borç bittiyse "Kaza orucu borcunuz yok." gelir. Ramazan sürerken bu düğme gizlidir (bugünün "Tuttum" düğmesiyle karışır); kalan borç tek satırda görünür ve düzeltilebilir. `flags.ramadanMode` kapalıysa düğme her zaman görünür.
- **KO-FR-012** Bu yıl (miladi) tutulan kaza orucu sayısı gösterilir. Elle düzeltme bu sayacı değiştirmez.
- **KO-FR-013** Uygulama borcu hesaplamaz; yaş, geçmiş yıl ya da özel hal sormaz.

### Ramazan günleri
- **KO-FR-020** Ramazan sürerken oruç ekranında bugün en üstte, önceki günler onun altında yeniden eskiye listelenir. Gelecek günler gösterilmez. Ramazan bittikten sonra liste, sonraki Ramazan başlayana kadar açık kalır. Bitmiş Ramazan'ın listesi yalnızca o dönemde en az bir işaret varsa görünür; hiç işaretlenmemiş bir ay boş satırlarla gösterilmez.
- **KO-FR-021** Geçmiş günler ve bugün işaretlenebilir, gelecek günler işaretlenemez. Bugün "Tuttum" ancak Akşam vakti girince seçilir; "Tutmadım" gün boyu seçilebilir. İşaret "İşareti kaldır" ile kaldırılır; seçili düğmeye yeniden dokunmak etkisizdir.
- **KO-FR-022** "Tutmadım" seçilince "Kaza borcuna eklensin mi?" sorulur: "Borca ekle" / "Şimdi değil". Yanıtsız kapatmak "Şimdi değil" sayılır. Hiçbir durumda kendiliğinden eklenmez.
- **KO-FR-023** Aynı gün borca en fazla bir kez eklenir. "Şimdi değil" denen gün için "Borca ekle" eylemi satırda kalır.
- **KO-FR-024** Borca bağlı günün işareti "Tuttum" olur ya da kaldırılırsa borç 1 azalır (0'ın altına inmez) ve bağ kalkar. Bu azalma "bu yıl tutulan" sayacına yazılmaz.
- **KO-FR-025** İşaretsiz günler borç, eksik ya da uyarı olarak gösterilmez.
- **KO-FR-026** İşaretler takvim gününe bağlıdır. Ramazan tarihi panelden düzeltilirse aralık dışında kalan işaret saklanır ama listede ve sayımda yer almaz.
- **KO-FR-027** `flags.ramadanMode` kapalıysa Ramazan günleri görünmez; kaza borcu çalışmayı sürdürür.

### Hatırlatma
- **KO-FR-030** "Ramazan'dan önce hatırlat" anahtarı varsayılan kapalıdır. Açıksa ve borç 0'dan büyükse, sıradaki Ramazan'ın başlangıcından 30 gün önce yerel saatle 10.00'da tek bildirim kurulur.
- **KO-FR-031** Bildirim kilit ekranında görünebileceği için borç sayısını ve "kaza" sözcüğünü içermez. Metin: "Ramazan'a 30 gün kaldı" / "Oruç takibine göz atmak ister misiniz?"
- **KO-FR-032** O an geçmişse o yıl bildirim kurulmaz. Oruç ekranı Ramazan'a kalan günü her durumda yazar.
- **KO-FR-033** Hatırlatma 64 sınırı içinde en fazla 1 yer kullanır. Vakit, sahur, ön hatırlatma, kerahat, dini gün ve yedek bildirimlerinden yer almaz; gerekirse ayet/hadisten alır, yer yoksa kurulmaz.
- **KO-FR-034** Hatırlatma açılırken bildirim izni hiç sorulmamışsa istenir. İzin reddedilmişse bu yazılır ve Ayarlar'a geçiş sunulur.

### Kalite
- **KO-NFR-001** Veri yalnızca App Group içinde saklanır. Ağa, anonim metriğe ve loglara yazılmaz; yeni izin ya da SDK yoktur.
- **KO-NFR-002** Oruç ekranı ve ondan açılan sayfalar görünürken **oturum kaydı durur**. Örtmek yetmez: dokunma konumu hangi günün nasıl işaretlendiğini gösterir (spec 018, Bilinen sınırlar). Bu ekranların dışında oruç verisi gösteren her öğe `.replayMasked()` alır.
- **KO-NFR-003** İşaretler en fazla son iki Ramazan için tutulur. Budama yalnızca işaretleri siler, borcu değiştirmez.
- **KO-NFR-004** VoiceOver, Dynamic Type AX5 ve koyu mod desteklenir. Durum yalnızca renkle anlatılmaz.
- **KO-NFR-005** Metinler String Catalog'da (TR, EN) ve panel metin paketindedir. Bozuk ya da eksik kayıt uygulamayı çökertmez.

## Arayüz
> Onaylı taslak (2026-12-26): `docs/design/kaza-orucu-mockup.html`. Dil: sade satırlar; kart, rozet, gradyan yok.

- **Vakitler ekranı**: Listenin altında, "Namaz takibi"nin yanında "Oruç takibi" satırı. Satırda sayı yazmaz; işaretleme ana ekranda yapılmaz (KO-NFR-002).
- **Oruç ekranı, Ramazan dışında**: Kalan borç, "Düzenle", bu yıl tutulan, "1 kaza orucu tuttum", geri al; Ramazan'ın başlangıcı ve kalan gün. Son biten Ramazan'ın günleri varsa en altta.
- **Oruç ekranı, Ramazan'da**: Bugün için "Tuttum" / "Tutmadım", kalan borç satırı, önceki günler. İşaretli satıra dokununca işaret değişir ya da kaldırılır.
- **Ayarlar › Oruç takibi**: Aç/kapa, Ramazan'dan önce hatırlat, oruç verisini sil.

## Kabul kriterleri
- **AC-1** Namaz takibi kapalı, oruç takibi açıkken oruç satırı görünür. Kapatıp açınca borç aynıdır (KO-FR-001).
- **AC-2** Borç 0 iken "1 kaza orucu tuttum" görünmez. 5 iken borç 4, yıl sayacı +1 olur; geri al ikisini de eski hâline getirir (KO-FR-011, 012).
- **AC-3** Akşam'dan önce bugün "Tuttum" seçilemez, "Tutmadım" seçilir. Yarın işaretlenemez (KO-FR-021).
- **AC-4** "Tutmadım" → "Şimdi değil" borcu değiştirmez; "Borca ekle" 1 artırır. Aynı gün ikinci kez eklenemez (KO-FR-022, 023).
- **AC-5** Borca bağlı gün "Tuttum" yapılınca borç 1 azalır, yıl sayacı değişmez. Borç 0 ise 0 kalır (KO-FR-024).
- **AC-6** Saat dilimi İstanbul'dan Berlin'e değişince işaretler aynı günlerde kalır. Ramazan başlangıcı 1 gün kayınca aralık dışındaki işaret sayılmaz, silinmez (KO-FR-026).
- **AC-7** Başlangıç 2027-02-08 ise hatırlatma 2027-01-09 10.00'a kurulur. Borç 0 ise, anahtar kapalıysa ya da an geçmişse kurulmaz; metinde sayı yoktur (KO-FR-030…032).
- **AC-8** Bütçe doluyken hatırlatma eklenince toplam 64'ü aşmaz ve korunan türlerin hiçbiri düşmez (KO-FR-033).
- **AC-9** Oruç ekranı açılınca kayıt durur, çıkınca yalnızca kullanıcı ayarı izin veriyorsa başlar. Uygulama arka plandan bu ekrana dönünce kayıt başlamaz (KO-NFR-002).
- **AC-10** Üçüncü Ramazan'da en eski Ramazan'ın işaretleri silinir, borç değişmez. Oruç ve namaz silme eylemleri birbirinin verisine dokunmaz (KO-NFR-003, KO-FR-002).

## Kapsam dışı
- Kefaret, fidye, adak ve nafile oruç; borcu yıllara bölmek.
- Otomatik borç hesabı, oruç tutmama nedeni.
- Kaza orucu tutulan günlerin takvimi, grafik, seri, rozet.
- Widget, Live Activity, iCloud eşitleme, dışa aktarma.

## Kararlar
1. Ayrı aç/kapa: oruç takibi isteyen herkes namaz takibi istemez.
2. Ayrı panel bayrağı yok: `flags.tracking` aynı veri türünü kapsar; sözleşme ve backend değişmez.
3. Oruç ekranında kayıt örtülmez, durdurulur. Tutulmayan günler sağlık bilgisi sezdirebilir.
4. Bildirimde sayı yazmaz; aynı nedenle.

## Açık sorular
1. **İlmi inceleme (#39):** "Tutmadım", "Kaza borcuna eklensin mi?" ve "Borca ekle" ifadeleri uygun mu; kefaret gerektiren durum için kısa bir not gerekir mi? Not eklenene kadar uygulama hüküm bildirmez.
