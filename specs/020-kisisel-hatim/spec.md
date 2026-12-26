# Spec 020: Kişisel hatim ve Ramazan mukabelesi

Issue: [#225](https://github.com/alikvkli/huzur/issues/225) · Önkoşul: spec 019 (kişisel hatırlatma girişi, `.replaySuspended()`) · İlmi inceleme: #39

## Neden
Hatim haftalara yayılır; kullanıcı hangi cüzde kaldığını ve bitiş gününe yetişip yetişmeyeceğini unutur. Ramazan'da mukabele takip eden de kaçırdığı günü bilmek ister. Vakit bunu cüz işaretleri ve sade bir günlük hedefle tutar.

## Terimler
- **Hatim**: 30 cüzün okunması. Birim cüzdür; sayfa tutulmaz.
- **Mukabele**: Süresi o yılın Ramazan'ı olan hatim.
- **Beklenen(g)**: Süreli hatimde `g`. günün sonunda bitmiş olması planlanan cüz sayısı: `⌊30 × g / G⌋`. `G` toplam gün sayısıdır; ilk ve son gün dahildir.
- **Gün**: Seçili konumun saat dilimindeki takvim günü.

## Kullanıcı senaryoları
1. **Ayşe, mukabele.** Camide her gün bir cüz takip ediyor. "Bugün 12. cüz" yazısını görüp işaretliyor. 11'i kaçırmış; "Önceki günlerden 1 cüz kaldı" satırını görüyor.
2. **Mehmet, bir ay.** 30 günde bitirmek istiyor. Cüzleri sırasız okuyor; hedef yalnızca sayıya bakıyor.
3. **Fatma, süresiz.** Tarih seçmiyor. Yalnızca nerede kaldığını görüyor, hedef görmüyor.
4. **Ali, geç başladı.** Ramazan'ın 10. günü mukabele açıyor ve ilk 9 cüzü tek adımda okundu sayıyor.
5. **Zeynep, ikisi birden.** Mukabelenin yanında kendi hatmini de sürdürüyor.

## Gereksinimler

### Hatim oluşturma
- **HT-FR-001** Kullanıcı süre seçerek hatim başlatır: **Ramazan mukabelesi**, **Haftalık** (7 gün), **Aylık** (30 gün), **Tarih seç** (bugünden en fazla 365 gün sonrası) ya da **Süresiz**. İsim isteğe bağlıdır (en fazla 40 karakter).
- **HT-FR-002** Aynı anda en fazla bir mukabele ve bir kişisel hatim sürer. Yenisi için o türdeki bitirilir ya da silinir.
- **HT-FR-003** Mukabele, Ramazan'a 30 gün kala ve Ramazan sürerken başlatılabilir. Daha erken bakıldığında seçenek pasif görünür ve başlatılabileceği günü yazar. Ramazan başlamışsa önceki günlerin cüzlerini tek adımda okundu saymak önerilir; kendiliğinden işaretlenmez.
- **HT-FR-004** Mukabelenin tarihleri uygulamanın Ramazan takviminden okunur, kopyalanmaz. Takvim panelden düzeltilirse plan da düzelir, işaretler korunur.
- **HT-FR-005** Süren kişisel hatmin adı ve bitiş tarihi değiştirilebilir ya da hatim süresiz yapılabilir. İşaretler korunur.

### Cüz işaretleme
- **HT-FR-010** Cüzler 1–30 ızgarasında gösterilir. Dokunmak okundu işaretini koyar ya da kaldırır. Sıra zorunlu değildir.
- **HT-FR-011** "Toplu işaretle" eylemi "Hangi cüze kadar okudunuz?" diye sorar; dokunulan cüze kadar 1'den başlayarak hepsini işaretler. Seçim yapılmadan vazgeçilebilir. 30 cüz okunmuşken eylem görünmez. Hemen ardından geri alınabilir; geri alma yalnızca o eylemin eklediği işaretleri kaldırır.
- **HT-FR-012** 30 cüz işaretlenince "Hatim tamamlandı" ve "Hatmi bitir" görünür. Kullanıcı bitirene kadar işaret kaldırılabilir; hatim kendiliğinden kapanmaz.
- **HT-FR-013** Bitirilen hatim adı, türü, başlangıç ve bitiş günüyle geçmişe geçer. Bitirdikten sonra yeni hatim başlatılabilir. Ekrandan ayrılana kadar "Geri al" ile bitirme geri alınabilir; öteki hatim sürerken de böyledir. Hızlı ikinci dokunuş öteki hatme yazılmaz.
- **HT-FR-014** Yarım hatim silinebilir (onaylı); geçmişe yazılmaz. Geçmişten kayıt silinebilir.
- **HT-FR-015** Izgaranın üstündeki ana düğme tek dokunuşla bir cüz işaretler ("12. cüzü okudum"). Mukabelede bugünün okunmamış ilk cüzünü, kişisel hatimde okunmamış en küçük cüzü seçer. Mukabelede bugünün cüzleri bitmişse düğmenin yerinde "12. cüz okundu" bilgisi durur ve ızgara yer değiştirmez; Ramazan sürmüyorsa düğme görünmez. 30 cüz okunmuşsa yerini "Hatmi bitir" alır.

### Günlük hedef
- **HT-FR-020** **Mukabele**: Bugünün cüzleri `Beklenen(g−1)+1 … Beklenen(g)` aralığıdır. 30 günlük Ramazan'da her güne bir cüz, 29 günlük Ramazan'da son güne 29. ve 30. cüz düşer.
- **HT-FR-021** Mukabelede önceki günlerden kalan, `1 … Beklenen(g−1)` aralığında işaretlenmemiş cüz sayısıdır.
- **HT-FR-022** **Süreli kişisel hatim**: Yalnızca sayıya bakılır. Bugünün hedefi `max(0, Beklenen(g) − okunan)`; önceki günlerden kalan `max(0, Beklenen(g−1) − okunan)`.
- **HT-FR-023** Bugün için hedef kalmadıysa "Bugünün hedefi tamam" yazar. Önceki günlerden kalan 0 ise o satır görünmez.
- **HT-FR-024** Süresiz hatimde hedef yoktur; okunan sayı ve sıradaki ilk okunmamış cüz gösterilir.
- **HT-FR-025** Süre bitince "Süre doldu, 4 cüz kaldı" yazar. İşaretleme sürer. Kişisel hatimde yeni tarih ya da süresiz seçeneği sunulur; mukabele olduğu gibi tamamlanabilir.
- **HT-FR-027** Kişisel hatmin bitiş tarihi değişince kalan cüzler o günden yeni tarihe dağıtılır; önceki süreden kalan taşınmaz. Süresizden tarihliye geçişte de böyledir.
- **HT-FR-026** Metinler yargılamaz: "geride kaldın", "kaçırdın" gibi ifadeler, seri, rozet ve yüzdelik başarı yoktur.

### Hatırlatma
- **HT-FR-030** "Okuma hatırlatması" anahtarı varsayılan kapalıdır; açılınca saat seçilir (varsayılan 21.00). Bütün süren hatimler için ortaktır ve günde en fazla bir bildirim gelir.
- **HT-FR-031** Bugünden başlayarak en fazla 3 gün kurulur ve plan her yenilendiğinde uzar. Uygulama uzun süre açılmazsa hatırlatma kendiliğinden susar.
- **HT-FR-032** Hedefi o gün için tamamlanmış ve süresi dolmuş hatimler bildirim üretmez. Süresiz hatim, bitene kadar her gün sayılır. Mukabele başlamadan bildirim gelmez.
- **HT-FR-033** Süreli hatmin son gününde bildirim "Hatminizin son günü" başlığını taşır. Bildirim, hatim başladığı anda kurulur; HT-FR-031'deki 3 gün sınırına girmez ve hatim başına 1 yer kullanır. Aynı günün günlük bildirimi kurulmaz.
- **HT-FR-034** Bildirimler hatim adını ve cüz sayısını içermez. Aynı güne iki son gün denk gelirse tek bildirim kurulur.
- **HT-FR-035** Hatim en fazla 5 yer kullanır. Vakit, sahur, ön hatırlatma, kerahat, dini gün, oruç ve yedek bildirimlerinden yer almaz; gerekirse ayet/hadisten alır. Yer yetmezse önce günlük, sonra son gün bildirimi düşer.

### Açma, kapama ve silme
- **HT-FR-040** Ayarlar'da "Hatim takibi" anahtarı vardır ve varsayılan açıktır. Kapatınca giriş ve bildirimler kalkar, kayıt silinmez.
- **HT-FR-041** "Hatim verisini sil" (onaylı) süren ve biten bütün hatimleri siler; tercihler kalır.
- **HT-FR-042** `flags.tracking` kapalıysa özellik görünmez. `flags.ramadanMode` kapalıysa mukabele başlatılamaz ve hedefi gösterilmez; işaretleri korunur. Yeni bayrak eklenmez.

### Kalite
- **HT-NFR-001** Veri yalnızca App Group içinde saklanır. Ağa, anonim metriğe ve loglara yazılmaz; yeni izin ya da SDK yoktur.
- **HT-NFR-002** Hatim ekranları görünürken oturum kaydı durur (`.replaySuspended()`): ızgaradaki dokunma konumu okunan cüzü gösterir. Bu ekranların dışında hatim verisi gösteren öğe `.replayMasked()` alır.
- **HT-NFR-003** Geçmişte en fazla 100 hatim tutulur; eskisi düşer.
- **HT-NFR-004** VoiceOver cüzü "12. cüz, okundu" diye okur. AX5'te ızgara daha az sütuna iner; dokunma alanı en az 44×44'tür. Durum yalnızca renkle anlatılmaz.
- **HT-NFR-005** Metinler String Catalog'da (TR, EN) ve panel metin paketindedir. Bozuk ya da eksik kayıt uygulamayı çökertmez.

## Arayüz
> Onaylı taslak (2026-12-26): `docs/design/kisisel-hatim-mockup.html`. Dil: sade satırlar; kart, rozet, gradyan yok.

- **Giriş**: İbadet sekmesindeki Hatim bölümü (spec 021). O iş bitene kadar Vakitler listesinin altında geçici "Hatim" satırı vardır; ilerleme yazmaz.
- **Hatim ekranı**: Süren hatim yoksa tek cümle ve "Hatim başlat". Varsa bugünün hedefi, önceki günlerden kalan, ana düğme, "12 / 30", ızgara (standart yazı boyutunda 5 sütun) ve "Toplu işaretle". İki hatim birlikte sürüyorsa üstte aralarında geçiş yapan seçim vardır. Altta "Hatmi düzenle" ve "Biten hatimler".
- **Hatim başlat**: Süre seçimi, isteğe bağlı ad, tarih; tarih seçilince günlük hedefin önizlemesi.
- **Ayarlar › Hatim takibi**: Aç/kapa, okuma hatırlatması ve saati, hatim verisini sil.

## Kabul kriterleri
- **AC-1** Bir mukabele ve bir kişisel hatim birlikte sürer; aynı türden ikincisi başlatılamaz (HT-FR-002).
- **AC-2** Ramazan 2027-02-08'de başlıyorsa mukabele 2027-01-08'de başlatılamaz, 2027-01-09'da başlatılır (HT-FR-003).
- **AC-3** 30 günlük Ramazan'da 12. günün cüzü 12'dir. 29 günlük Ramazan'da 28. gün 28, 29. gün 29 ve 30'dur (HT-FR-020).
- **AC-4** Mukabelenin 12. gününde 1–10 ve 12 okunmuşsa bugünün hedefi tamamdır, önceki günlerden 1 cüz kalır (HT-FR-021, 023).
- **AC-5** 7 günlük hatimde beklenen dizi 4, 8, 12, 17, 21, 25, 30'dur. 2. gün başında 3 cüz okunmuşsa bugünün hedefi 5, önceki günden kalan 1'dir (HT-FR-022).
- **AC-6** 60 günlük hatmin 1. gününde hedef 0'dır ve "Bugünün hedefi tamam" yazar (HT-FR-022, 023).
- **AC-7** 2 ve 5 okunmuşken 7 seçilerek "Toplu işaretle" 1–7'yi işaretler; geri al yalnızca 2 ve 5'i bırakır (HT-FR-011).
- **AC-8** 30. cüz işaretlenince hatim sürer durumda kalır; "Hatmi bitir" sonrası geçmişe geçer (HT-FR-012, 013).
- **AC-9** Ramazan başlangıcı 1 gün kayınca bugünün cüzü yeniden hesaplanır, işaretler aynı kalır (HT-FR-004).
- **AC-10** Bugünün hedefi tamamsa bugün bildirim yoktur. 30 günlük hatimde son gün bildirimi ilk günden kuruludur. Metinlerde ad ve sayı yoktur (HT-FR-031…034).
- **AC-11** Bütçe doluyken toplam 64'ü aşmaz, korunan türler düşmez; yer darsa son gün bildirimi günlükten önce yer alır (HT-FR-035).
- **AC-12** Hatim ekranında kayıt durur, çıkınca kullanıcı ayarına göre sürer. Kapatıp açınca veriler aynıdır (HT-NFR-002, HT-FR-040).
- **AC-13** Mukabelenin 12. gününde 1–10 okunmuşsa ana düğme 12'yi işaretler ve yerini "12. cüz okundu" bilgisine bırakır. Kişisel hatimde 1–6 ve 30 okunmuşsa 7'yi işaretler (HT-FR-015).

## Kapsam dışı
- **Hatim grubu**: davet kodu, cüz paylaşımı, ortak ilerleme. Sunucu, üye anahtarı ve Anayasa I/VI değişikliği ister; ayrı spec'tir.
- Kur'an metni, meal, ses, sayfa ya da sure takibi, hatim duası metni.
- Widget, Live Activity, iCloud eşitleme, dışa aktarma, grafik.

## Kararlar
1. Mukabelede belirli cüz, kişisel hatimde sayı esas alınır: mukabelede her günün cüzü bellidir, kişisel okumada sıra serbesttir.
2. Aşağı yuvarlama: 29 günlük Ramazan'da günde bir cüz düzeni bozulmaz, kalan son güne düşer.
3. Hatırlatma en fazla 3 gün ileri kurulur: her güne yer ayırmak 14 günlük vakit planını daraltırdı.
4. Hatim modeli grup alanı taşımaz. Grup işi cüz ızgarasını ve plan hesabını yeniden kullanır, saklama biçimini kendi spec'inde belirler.
5. ~~Vakitler ekranında namaz, oruç ve hatim ayrı satır kalır.~~ Yeni karar (2026-12-26): İbadet sekmesinde toplanır (spec 021).

## Açık sorular
1. **İlmi inceleme (#39):** "Mukabele" adı tek başına okuyan için de uygun mu, yoksa "Ramazan hatmi" mi denmeli? Taslakta "Ramazan mukabelesi" kullanılır.
