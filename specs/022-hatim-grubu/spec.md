# Spec 022: Hatim grubu

Issue: [#230](https://github.com/alikvkli/huzur/issues/230) · Önkoşul: spec 020 (cüz ızgarası, hatırlatma), spec 021 (İbadet sekmesi) · Durum: onaylandı (2026-12-27); ekran taslağı onaylandı (2026-12-27)

## Neden
Aileler ve arkadaş grupları hatmi mesajlaşma gruplarında paylaşır. Liste elle güncellenir, iki kişi aynı cüzü alır, kimin okuduğu belli olmaz. Vakit bu listeyi herkesin aynı anda gördüğü tek bir ızgaraya çevirir.

## Terimler
- **Grup**: Aynı hatmi paylaşan, davetle katılmış kişiler.
- **Kurucu**: Grubu yöneten tek üye. Diğer bütün hakları üyelerle aynıdır.
- **Tur**: Grubun 30 cüzlük bir hatmi. Grup art arda turlar yapabilir.
- **Cüz durumu**: `boş`, `alındı` (sahibi var) ya da `okundu`.
- **Üye anahtarı**: Katılırken cihazın yalnızca o grup için ürettiği rastgele gizli değer. Kişiyi başka bir grupla ya da kayıtla ilişkilendirmez.

## Kullanıcı senaryoları
1. **Ayşe, kurucu.** Ramazan için "Aile hatmi" açıyor ve bağlantıyı aile grubuna atıyor. Herkes cüzünü seçiyor.
2. **Mehmet, üye.** Bağlantıya dokunuyor, adını yazıyor, boştaki 12. ve 13. cüzü alıyor. Okudukça işaretliyor.
3. **Ayşe, dağıtıyor.** Üç gün sonra 6 cüz boşta. İkisini Mehmet'e, dördünü Zeynep'e veriyor ve güncel listeyi aile grubunda paylaşıyor.
4. **Zeynep, yetişemiyor.** Bir cüzü bırakıyor; cüz yeniden boşa çıkıyor.
5. **Ali ile Fatma aynı anda.** İkisi de 5. cüze dokunuyor. İlk istek kazanıyor; diğeri "5. cüzü az önce Ali aldı" yazısını görüyor.
6. **Haftalık grup.** Hatim bitince Ayşe yeni tur başlatıyor; üyeler aynı kalıyor, cüzler boşalıyor.

## Gereksinimler

### Grup kurma ve davet
- **HG-FR-001** Kullanıcı grup adı (1–40 karakter), kendi takma adı (1–20 karakter) ve süreyle grup kurar. Süreler: **Haftalık** (7 gün), **Aylık** (30 gün), **Ramazan**, **Tarih seç** (en fazla 365 gün) ve **Süresiz**.
- **HG-FR-002** Ramazan seçeneği HT-FR-003'teki tarihlerde açılır; başlangıç ve bitiş günü uygulamanın Ramazan takviminden okunur.
- **HG-FR-003** Her grubun 8 karakterlik bir davet kodu ve kodu taşıyan bir bağlantısı vardır. Kodda karışan harf ve rakamlar (0/O, 1/I/L) kullanılmaz. Kod sayfa adresinin `#` bölümünde taşınır; web sunucusuna gitmez. Aynı bağlantı cihazda üretilen karekodla da gösterilir.
- **HG-FR-004** Uygulama yüklüyse bağlantı katılma ekranını açar. Yüklü değilse kodu ve App Store bağlantısını gösteren sayfa açılır; kullanıcı kodu uygulamaya elle girebilir.
- **HG-FR-005** Katılmadan önce yalnızca grup adı, süre ve üye sayısı görünür. Üye adları ve cüzler katılınca görünür.
- **HG-FR-006** Takma ad grup içinde tektir (büyük-küçük harf ayrımı yapılmaz) ve her grupta farklı olabilir. Üye kendi adını değiştirebilir. Gerçek ad istenmez.
- **HG-FR-007** Grupta en fazla 100 üye bulunur. Bir cihaz en fazla 10 grupta olabilir.
- **HG-FR-008** Kurucu davet kodunu yenileyebilir; eski kod hemen geçersiz olur.

### Cüz alma ve okuma
- **HG-FR-010** Üye boştaki herhangi bir cüzü alır. Sayı sınırı yoktur.
- **HG-FR-011** Aynı cüze gelen isteklerden sunucuya ilk ulaşan kazanır. Diğerine cüzü kimin aldığı söylenir ve ızgara yenilenir.
- **HG-FR-012** Üye kendi okunmamış cüzünü bırakabilir. Kurucunun verdiği cüz de bırakılabilir.
- **HG-FR-013** Üye kendi cüzünü okundu işaretler ve kendi işaretini kaldırabilir. Kurucu dahil hiç kimse başkasının cüzünü okundu işaretleyemez ya da okundu işaretini kaldıramaz.
- **HG-FR-014** Grup cüzü kişisel hatme yazılmaz, kişisel hatimdeki işaret de gruba yazılmaz.

### Kurucunun dağıtması
- **HG-FR-020** Kurucu bir ya da birkaç boş cüz seçip bir üyeye verir. Onay beklenmez, cüz hemen o üyenindir.
- **HG-FR-021** Kurucu okunmamış bir cüzü boşa çıkarabilir ya da başka üyeye aktarabilir.
- **HG-FR-022** Kurucunun verdiği cüz, üye grubu ilk açtığında sıradaki cüzünün altındaki "Kurucu size verdi" yazısıyla bildirilir. v1'de anlık bildirim yoktur; üye seçme sayfası bunu yazar ve HG-FR-023'ü önerir.
- **HG-FR-023** Her üye güncel dağılımı metin olarak paylaşabilir ("1. cüz: Ayşe, okundu"). Metin cihazda üretilir ve sistemin paylaşım ekranıyla gider.
- **HG-FR-024** Kurucu üyeyi gruptan çıkarabilir (onaylı). Üyenin okunmamış cüzleri boşa çıkar ve davet kodu yenilenir.

### Turlar ve süre
- **HG-FR-030** 30 cüz okununca bütün üyeler "Hatim tamamlandı" görür. Yeni tur başlayana kadar üye kendi işaretini kaldırabilir.
- **HG-FR-031** Hatim tamamlanınca ya da süre dolunca kurucu yeni tur başlatabilir. Üyeler kalır, cüzler boşalır, süre yeniden seçilir. Eksik cüz varsa kaçının okunmadığını söyleyen onay istenir.
- **HG-FR-032** Süre dolunca cüz almak ve işaretlemek sürer. Kurucu bitiş tarihini uzatabilir ya da turu süresiz yapabilir.
- **HG-FR-033** Yalnızca kaç hatmin tamamlandığı tutulur. Önceki turların kişi ve cüz dağılımı silinir.

### Ayrılma ve silme
- **HG-FR-040** Üye istediği an ayrılır. Takma adı ve anahtarı sunucudan hemen silinir, okunmamış cüzleri boşa çıkar, okudukları "Ayrılan üye" adıyla okunmuş kalır.
- **HG-FR-041** Kurucu ayrılmadan önce kuruculuğu bir üyeye devreder ya da grubu siler. Grupta tek başınaysa ayrılmak grubu siler.
- **HG-FR-042** Grubu silmek (onaylı) bütün veriyi sunucudan hemen siler. Üyeler sonraki açılışta "Bu grup artık yok ya da gruptan çıkarıldınız" görür; sunucu ikisini ayırt eden kayıt tutmaz.
- **HG-FR-043** 90 gün boyunca hiçbir değişiklik olmayan grup sunucudan kendiliğinden silinir. Süren turun bitiş günü daha ilerideyse 90 gün o günden sayılır.

### Hatırlatma
- **HG-FR-050** Süreli turun son gününde okunmamış cüzü olan üyeye cihazda kurulan bir bildirim gelir. Spec 020'deki "Okuma hatırlatması" anahtarına ve saatine uyar.
- **HG-FR-051** Bildirim grup adını, kişi adını ve cüz numarasını içermez. Aynı günün hatim bildirimleri tek bildirimde birleşir.
- **HG-FR-052** Kişisel hatim ve grup bildirimleri birlikte HT-FR-035'teki 5 yeri aşmaz.

### Çevrimdışı
- **HG-FR-060** Bağlantı yokken grubun son görülen hali ve "Son güncelleme" zamanı gösterilir.
- **HG-FR-061** Kendi cüzünü okundu işaretlemek çevrimdışı da çalışır, bağlantı gelince gönderilir. Cüz bu arada başkasına geçmişse işaret düşer ve kullanıcıya söylenir. Diğer eylemler bağlantı ister ve düğmeleri nedenini yazar.
- **HG-FR-062** Grup ekranı açılınca, çekip yenileyince ve ekran açık kaldıkça güncellenir (rev. 2026-12-27, #250). Ekran açık ve uygulama öndeyken sunucuya canlı bağlantı kurulur; başkasının değişikliği birkaç saniye içinde görünür. Bağlantı yalnızca "grup değişti" haberini taşır. Kurulamazsa ya da koparsa 30 saniyede bir yenileme sürer ve kullanıcıya hata gösterilmez. Grubu olmayan kullanıcının cihazı bu sunucu uçlarına hiç istek atmaz.

### Gizlilik ve güvenlik
- **HG-NFR-001** Sunucuda yalnızca şunlar tutulur: grup adı, süre, tur sayısı, davet kodu, takma ad, üye anahtarının özeti, cüzlerin sahibi ve durumu, son değişiklik günü. Konum, şehir, cihaz modeli, IP, rehber, telefon, e-posta ve okuma saati tutulmaz.
- **HG-NFR-002** İlk grup kurma ya da katılma sayfasında, düğmenin hemen üstünde neyin sunucuda saklandığı, kimin gördüğü ve devam etmenin kabul anlamına geldiği tek cümleyle yazar; "Ayrıntılar" aydınlatma metnini açar. Ayrı kutu yoktur, "Grubu kur" ya da "Gruba katıl" düğmesine basmak rızadır. Düğmeye basılmadan kullanıcıya ait hiçbir bilgi gönderilmez; tek istisna, kullanıcının açtığı davetin adını göstermek için yalnızca davet kodunu taşıyan önizleme isteğidir. Rıza, bütün gruplardan ayrılarak geri alınır.
- **HG-NFR-003** Üye anahtarı cihazda Anahtar Zinciri'nde, sunucuda yalnızca özet olarak durur. iCloud ile eşitlenmez.
- **HG-NFR-004** Takma ad, grup adı, davet kodu, anahtar ve IP loglara yazılmaz. Grup kullanımı anonim metriğe eklenmez.
- **HG-NFR-005** Kod denemesi ve grup kurma, contract §7.6'daki kısa ömürlü IP özetiyle hız sınırına girer. Yanlış, eski ve silinmiş kod aynı yanıtı alır.
- **HG-NFR-006** Üye yalnızca kendi grubunun verisini görür; yetki her istekte sunucuda denetlenir.
- **HG-NFR-007** Grup, davet ve rıza ekranları açıkken oturum kaydı durur (`.replaySuspended()`).
- **HG-NFR-008** Grup adı ve takma ad yalnızca harf, rakam, boşluk ve sınırlı noktalama alır; adres ve uygunsuz sözcükler reddedilir. Üye grubu bildirebilir. Yönetici panelde yalnızca bildirilen grubun adını ve takma adlarını görür, grubu silebilir; cüz bilgisini görmez.

### Kalite
- **HG-NFR-010** `flags.hatimGroups` kapalı ya da eksikse özellik görünmez. `flags.tracking` kapalıysa da görünmez. Kapatmak veriyi silmez.
- **HG-NFR-011** "Hatim takibi" kapalıysa gruplar da gizlenir. Kapatırken gruplardan ayrılmış olunmadığı yazar.
- **HG-NFR-012** VoiceOver cüzü "12. cüz, Mehmet aldı, okunmadı" diye okur. Durum yalnızca renkle anlatılmaz, AX5 desteklenir.
- **HG-NFR-013** API platformdan bağımsızdır; Android aynı uçları kullanır ve aynı gruba katılabilir.
- **HG-NFR-014** Grup kullanılmadığında uygulamanın çevrimdışı davranışı, vakit hesabı ve bildirimleri değişmez. Sunucu hatası bunları etkilemez.
- **HG-NFR-015** Metinler yargılamaz: kimin geciktiği, sıralama ve kişi başı sayı karşılaştırması gösterilmez.

## Arayüz
> Onaylı taslak (2026-12-27): `docs/design/hatim-grubu-mockup.html`. Bitince arayüz denetimi yapılır.

- **İbadet sekmesi**: Hatim bölümünün içinde her grup, küçük halkası ve tek cümlesiyle bir satır ("Sıradaki cüzünüz 14"). "Grup ekle" (hiç hatim yokken "Grupla oku") grup kurma ve kodla katılma seçeneklerini açar.
- **Grup ekranı**, yukarıdan aşağıya:
  1. Sıradaki cüzünüz, 30 parçalı ilerleme halkası ve "Okudum". Cüz yoksa "Cüzünüzü seçin", hepsi okunduysa "Cüzlerinizi okudunuz".
  2. "Cüz seç". Boş cüzler ana ekranda durmaz, ayrı sayfada açılır (rev. 2026-12-27, #245). Dokunarak seçilir; altta "2 cüzü al", kurucuda ayrıca "Bir üyeye ver" çıkar. Okunacak cüz varken bu bölüm tek satırdır.
  3. "Kim ne okuyor": kişi başına bir satır, okunan cüzler onay işaretli. "Cüz sırasıyla" 1–30 listesine geçer.
  4. "Listeyi paylaş".
- **Kişi sayfası**: Kişinin cüzleri. Kendi sayfasında okudum, işareti kaldır, bırak; kurucuda ayrıca cüz ver, boşa çıkar, kuruculuğu devret, gruptan çıkar.
- **Geri al**: Okudum, alma, verme ve boşa çıkarmadan sonra altta kısa süre görünür.
- **Grup kur** ve **Katıl**: Tek sayfa, ana düğme hep altta. Kurulunca davet kartı (ad, karekod, kod) açılır.
- **Hatim tamamlanınca**: Halka kapanır; kurucuda "Yeni tur başlat".
- **Grup bilgisi**: Davet, ad, süre, kendi adı, bildir, ayrıl ya da sil. Üye işlemleri kişi sayfasındadır.

## Kabul kriterleri
- **AC-1** İki üye aynı boş cüze aynı anda istek atınca yalnızca biri alır; diğeri sahibinin adını görür (HG-FR-011).
- **AC-2** Kurucu üç boş cüzü tek işlemde bir üyeye verir. Biri o anda alınmışsa hiçbiri verilmez ve hangisinin dolu olduğu yazılır (HG-FR-020).
- **AC-3** Kurucunun, başkasının okunmuş cüzünü boşaltma, aktarma ya da işaretini kaldırma isteğini sunucu reddeder (HG-FR-013, 021).
- **AC-4** Kurucu olmayan üyenin dağıtma, çıkarma, yeni tur ve silme isteklerini sunucu reddeder (HG-NFR-006).
- **AC-5** Üye ayrılınca takma adı veritabanında kalmaz; okunmamış cüzleri boş, okudukları okunmuş görünür (HG-FR-040).
- **AC-6** Yenilenen kodun eskisiyle katılınamaz; yanıt hiç var olmamış kodla aynıdır (HG-FR-008, HG-NFR-005).
- **AC-7** Uçak modunda okundu işareti konur, bağlantı gelince bir kez işlenir (HG-FR-061).
- **AC-8** 30 cüz okununca tamamlanan sayısı 1 artar; işaret kaldırılırsa geri düşer. Yeni turda 30 cüz boştur ve üyeler aynıdır (HG-FR-030, 031, 033).
- **AC-9** Son günü bugün olan turda okunmamış cüzü olan üyeye tek bildirim gelir, metninde ad ve sayı yoktur (HG-FR-050…052).
- **AC-10** Rıza verilmeden ve grup yokken ağ kaydında, kullanıcının açtığı davetin önizlemesi dışında grup uçlarına istek görülmez (HG-NFR-002, HG-FR-062).
- **AC-11** Bayrak eksikken hiçbir giriş görünmez; davet bağlantısı "Bu özellik şu an kapalı" der (HG-NFR-010).
- **AC-12** Süresi 90 günden eski, değişmemiş grup günlük temizlikte silinir (HG-FR-043).

## Kapsam dışı
- Sohbet, tepki, sıralama, herkese açık grup, grup arama.
- Anlık bildirim (push). Sunucuda cihaz belirteci tutmayı gerektirir.
- Hesap ve kaybolan üyeliğin kurtarılması. Yeni telefona şifreli yedekle geçilirse üyelik sürer, yoksa yeniden katılınır.
- Uygulaması olmayan kişiyi adıyla ekleyip onun yerine işaretleme (v1'de yok; spec bu haliyle onaylandı).
- Cüzleri kendiliğinden eşit dağıtma, sayfa ya da sure paylaşımı, web'den katılma, widget.

## Kararlar
1. Üye cüzünü kendisi seçer; kurucu da dağıtabilir (kullanıcı kararı, 2026-12-26).
2. Kurucunun verdiği cüz onay beklemez. Üye her zaman bırakabildiği için ek adım gerekmez.
3. Okundu işareti yalnızca sahibinindir. Bu, okuyanın kendi beyanıdır.
4. Hesap yerine grup başına anahtar: iki gruptaki aynı kişi sunucuda eşleştirilemez.
5. Anlık bildirim yerine metin paylaşımı: gruplar zaten bir mesajlaşma uygulamasında konuşur.

## Açık sorular
1. **Hukuk:** Hatme katılım dini inanç bilgisi sayılabilir ve KVKK'da özel nitelikli veridir. Rıza metni, rızanın ayrı kutu yerine düğmeyle alınması (HG-NFR-002), aydınlatma metni ve saklama süreleri yayından önce bir hukukçuya gösterilmelidir.
