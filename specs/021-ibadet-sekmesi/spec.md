# Spec 021: İbadet sekmesi

Issue: [#227](https://github.com/alikvkli/huzur/issues/227) · Önkoşul: spec 019 (#224) ve spec 020 (#225) · Değiştirdiği: spec 012 (NV-FR-010, 030)

## Neden
Namaz ve oruç takibi Vakitler listesinin altında iki küçük bağlantı olarak kalıyor ve fark edilmiyor; hatimle üçe çıkacaktı. Kullanıcı kararı (2026-12-26): takip özellikleri öne çıkar ve zikirmatikle birlikte tek sekmede toplanır.

## Kullanıcı senaryoları
1. **Ayşe, öğleden sonra.** İbadet sekmesini açıp öğle namazını işaretliyor, bugünün cüzünü okudu sayıyor. Başka ekrana geçmiyor.
2. **Mehmet, Ramazan akşamı.** Aynı ekranda "Tuttum" diyor.
3. **Fatma, zikir çekiyor.** Zikirmatik kartına basıp kaldığı sayaçtan sürdürüyor. Widget'tan gelince sayaç doğrudan açılıyor.
4. **Can, yalnızca zikirmatik kullanıyor.** Diğer takipleri Ayarlar'dan kapattı; sekmede yalnızca Zikirmatik görüyor.

## Gereksinimler

### Sekme
- **IB-FR-001** Sekme sırası Vakitler, Keşfet, İbadet, Ayarlar'dır (rev. 2026-12-27, #246). Zikirmatik sekmesi kalkar.
- **IB-FR-002** Sekme, dört bölümden en az biri kullanılabiliyorsa görünür. Hiçbiri yoksa gizlenir; seçiliyken gizlenirse Vakitler açılır (NV-FR-011).
- **IB-FR-003** Güncellemeden önce seçili kalmış Zikirmatik sekmesi İbadet olarak açılır.
- **IB-FR-004** (rev. 2026-12-28, #258) Üstte başlık ve gün durur. Altında kendi zemini olan kartlar: Namaz, yan yana Zikirmatik ve Oruç, Hatim. Hatim kapalıysa ikili kart en sondadır. Ramazan'da Oruç büyük kart olarak en üste geçer, Zikirmatik tam genişliğe yayılır; erişilebilirlik boylarında iki kart alt alta iner. Namaz ve Hatim kapalıysa Oruç ve Zikirmatik eylemli tam bölümdür; ekran boş kalmaz. Kapatılan ya da bayrağı kapalı bölüm hiç görünmez. Sekme simgesi diz çökmüş, elleri açık dua eden takkeli figürdür (özel `ibadet` sembolü).
- **IB-FR-005** Bölüm başlığı ya da küçük kart o özelliğin mevcut ekranını açar. Sekme değişip dönülünce açık ekran korunur; seçili sekmeye yeniden dokunmak köke döner.
- **IB-FR-006** Üstte bugünün tarihi, Ramazan'da ayrıca kaçıncı gün olduğu yazar. Gün, seçili konumun saat dilimine göredir ve ekran açıkken gece yarısı yenilenir.

### Bölümler
- **IB-FR-010** **Namaz** (rev. 2026-12-27, #248): Bugünün beş vakti yan yana sütunlardır: ad, işaret dairesi, saat. İçinde bulunulan vaktin sütunu belirgindir. Altta tam genişlikte "Öğle namazını kıldım" durur; işaretlenince yerini "Öğle namazı, Kılındı" ve "Geri al" alır. Gece yarısından imsaka kadar düğme dünün yatsısını dünün kaydına işaretler ve üstünde bu yazar. Güneş doğduktan sonra sabah işaretlenebilir ama vurgulanmaz, düğmenin üstünde vakit aralığı yazar. Erişilebilirlik boylarında sütunlar yerine satır listesi vardır; kurallar NT-FR-010 ve 011'dir. İşaret Vakitler'dekiyle aynı kayıttır, iki ekran hep aynıdır. Kaza borcu varsa başlıkta "12 kaza" yazar, yoksa yazmaz.
- **IB-FR-011** **Oruç, Ramazan dışında**: Küçük karttır; "18 gün kaza", borç yoksa "Kaza orucu borcunuz yok", hiç kayıt yoksa "Kaza orucunuzu ekleyin" yazar, eylemler kendi ekranındadır. Tam bölüm olarak göründüğünde (IB-FR-004): Borç varsa "18 gün kaza" ve "1 gün tuttum" görünür; düğme KO-FR-011'deki eylemdir ve yerini "Geri al"a bırakır. Hiç kayıt yoksa "Kaza orucunuzu ekleyin" ve borç girişini açan "Ekle" görünür. Borç bittiyse "Kaza orucu borcunuz yok" yazar, düğme görünmez.
- **IB-FR-012** **Oruç, Ramazan'da**: Bugünün sorusu ve "Tuttum" / "Tutmadım" görünür. Akşam kuralı ve borca ekleme sorusu KO-FR-021…024 ile aynıdır. Borç varsa başlıkta yazar. `flags.ramadanMode` kapalıysa IB-FR-011 geçerlidir.
- **IB-FR-013** **Hatim**: Süren hatmin bugünkü hedefi, 30 parçalı halkada okunan cüz sayısı ve "Okudum" görünür. Okudum `HatimPlan.primaryJuz` cüzünü işaretler ve "Geri al" sunar. Mukabelede önceki günlerden cüz kaldıysa alt satırda yazar. Hedef yoksa ya da tamamsa düğme görünmez; 30 cüz okunmuşsa "Hatmi bitir" hatim ekranını açar.
- **IB-FR-014** İki hatim sürüyorsa Ramazan'da mukabele, diğer günlerde kişisel hatim gösterilir; öteki başlığa dokununca açılan ekrandadır. Bölümün adı Ramazan'da mukabele gösterilirken "Mukabele"dir. Süren hatim yoksa tek cümle ve "Başlat" görünür. Hatim grupları aynı bölümde satır satır durur (HG spec 022); grup ekleme başlığın sağındaki "Grup ekle", hiç hatim ve grup yokken "Başlat"ın yanındaki "Grupla oku" menüsündedir. Yalnızca grup varsa kişisel hatim önerisi son satırdaki "Kişisel hatim başlat"tır (Ramazan'da "Hatim başlat").
- **IB-FR-015** **Zikirmatik**: Küçük karttır; sayı ve seçili zikrin adı yazar, dokununca sayaç açılır. Tam bölüm olarak göründüğünde (IB-FR-004): Seçili zikir, sayısı ve "Devam et" görünür; sayı 0 ise düğme "Başla"dır. İkisi de sayacı açar; bu ekranda sayılmaz. Zikir yoksa "Yeni zikir ekle" görünür ve düğmesi ekleme sayfasını açar.
- **IB-FR-016** "Geri al" o bölümdeki son eylemi geri alır ve ekrandan ayrılınca kalkar. Hatimde günün hedefi sürüyorsa 6 saniye sonra sıradaki cüze döner (VoiceOver açıkken süre işlemez). Düğme yerinde değiştiği için hızlı ikinci dokunuş işlemi geri almaz; namaz ve oruç işaretini de silmez.
- **IB-FR-017** Seri, rozet, yüzdelik başarı, toplam puan ya da yargılayan metin yoktur (NT-FR-032, HT-FR-026).

### Diğer ekranlar
- **IB-FR-020** Vakitler'deki "Namaz takibi", "Oruç takibi" ve "Hatim" satırları kalkar. Vakit satırlarındaki işaret daireleri kalır.
- **IB-FR-021** Zikirmatik widget'ı İbadet'i seçip sayacı doğrudan açar; geri dönünce İbadet kökü görünür. Oruç ve hatim bildirimleri İbadet'i seçip kendi ekranını açar. Önde açık sayfa varsa kapanır. Vakit ve dini gün hedefleri değişmez.
- **IB-FR-022** Özellik turu yeni düzene uyar: İbadet sekmesi tanıtılır, zikir adımı sekme kökündeki Zikirmatik kartını gösterir. Turu tamamlamış kullanıcıya yeniden gösterilmez.
- **IB-FR-023** Ayarlar'daki aç/kapa satırları yerinde kalır.

### Kalite
- **IB-NFR-001** Oruç ve hatim verisi burada da işaretlendiği için **sekme kökü görünürken oturum kaydı durur** (`.replaySuspended()`). Namaz ve Zikirmatik ekranlarının mevcut davranışı değişmez. Gizlilik metinleri bu ekranı da sayar.
- **IB-NFR-002** Yeni veri, ağ çağrısı, metrik, izin, SDK ya da panel bayrağı yoktur.
- **IB-NFR-003** Standart yazı boyutunda, 6,1 inç ekranda dört bölüm Ramazan'da da kaydırmadan görünür. Kaydırınca hiçbir satır sekme çubuğunun altında kalmaz.
- **IB-NFR-004** VoiceOver ("Öğle, kılındı"), Dynamic Type AX5, koyu mod ve en az 44 pt dokunma alanı. Büyük yazıda daireler alt alta satırlara döner, düğmeler metnin altına iner. Durum yalnızca renkle anlatılmaz.
- **IB-NFR-005** Metinler String Catalog'da (TR, EN) ve panel metin paketindedir.

## Arayüz
> Onaylı taslak (2026-12-26): `docs/design/ibadet-sekmesi-mockup.html`. Dil: ince çizgiyle ayrılan bölümler; kart, rozet yok.

## Kabul kriterleri
- **AC-1** Öğle İbadet'te işaretlenince Vakitler'de de işaretlidir; tersi de geçerlidir. Vakti girmemiş namaz iki yerde de pasiftir (IB-FR-010).
- **AC-2** Oruç ekranında borç 18 iken "1 gün tuttum" 17 yapar, "Geri al" 18'e ve eski yıl sayacına döner (IB-FR-011).
- **AC-3** Ramazan'da akşamdan önce "Tuttum" pasiftir; "Tutmadım" borca ekleme sorusunu açar (IB-FR-012).
- **AC-4** Mukabelenin 12. gününde "Okudum" 12. cüzü işaretler, "Geri al" kaldırır (IB-FR-013).
- **AC-5** Oruç takibi kapatılınca bölüm kaybolur. Dört bölüm de kapalıysa sekme kaybolur ve Vakitler açılır (IB-FR-002, 004).
- **AC-6** Zikirmatik widget'ı uygulama kapalıyken ve açıkken sayacı açar (IB-FR-021).
- **AC-7** Oruç bildirimi oruç ekranını İbadet içinde açar; özellik kapalıysa İbadet, o da yoksa Vakitler açılır (IB-FR-021).
- **AC-8** Kayıt izni açıkken İbadet köküne girince kayıt durur, Vakitler'e dönünce sürer (IB-NFR-001).
- **AC-9** Kayıtlı `dhikr` seçimiyle açılışta İbadet görünür (IB-FR-003).

## Kapsam dışı
Bölüm sıralamasını değiştirme, haftalık özet, hatim grupları, Ramazan ve kandil ibadet listesi, Android.

## Kararlar
1. Sekmenin adı "İbadet"tir; "Takip" zikir sayacını karşılamaz (kullanıcı onayı, 2026-12-26).
2. Spec 020'deki "namaz, oruç ve hatim Vakitler'de ayrı satır kalır" kararının yerini alır.
3. Taslaktaki "Bugün tuttum" düğmesi "1 gün tuttum" oldu: kaza orucu güne bağlı kaydedilmez, "bugün" yazsa ekran yeniden açıldığında işlenmemiş gibi görünür ve borç iki kez düşebilirdi.
