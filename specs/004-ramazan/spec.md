# Spec 004: Ramazan / imsakiye modu

Issue: #33 (R-004) · İlgili: #39 (UX-002, ilmi inceleme) · Görsel dil: `specs/002-ui-redesign`

## Neden
Ramazan'da kullanıcının günlük sorusu değişir: "Sıradaki vakit ne?" yerine "Sahur ne zaman bitiyor, iftara ne kadar kaldı?" diye sorar. Bugün bunun için Huzur dışında bir imsakiye açılıyor. Ramazan modu bu iki anı ön plana çıkarır ve ayın tamamını tek tabloda gösterir. Hesap Huzur'un mevcut, cihazdaki vakit motorundan gelir; yeni bir veri kaynağı ve ağ erişimi eklenmez.

## Terimler
- **Sahur sonu** = o günün **İmsak** vakti. **İftar** = o günün **Akşam** vakti. Yeni bir vakit hesaplanmaz (FR-001, FR-002 aynen geçerlidir).
- **Ramazan günü** = Hicri Ramazan ayının bir günü. Gece yarısından sonraki sahur, o günün orucuna aittir.
- **Mod etkin** = bugünün yerel tarihi, geçerli Ramazan aralığındadır (RM-FR-002) ve kullanıcı modu kapatmamıştır.

## Kullanıcı senaryoları
1. **Ayşe, ilk iftar.** Ramazan'ın ilk günü uygulamayı açıyor. Ana ekranın üstünde "İftara 2 sa 14 dk" yazıyor, iftar saati büyük puntoyla görünüyor. Kilit ekranındaki widget da aynı geri sayımı gösteriyor.
2. **Mehmet, sahur.** Saat 03:30. Uygulama "Sahurun bitmesine 1 sa 12 dk" gösteriyor. Ramazan'ın ilk günü sahur hatırlatmasını açmış; İmsak'tan 45 dk önce gelmesini ayarlamış.
3. **Zeynep, plan.** Ayın 20. gününde arkadaşlarını iftara davet edecek. İmsakiye tablosundan o günün iftar saatine bakıyor.
4. **Ali, Ramazan'a 30 gün kala.** Ayarlar'ı açınca "İmsakiye" satırını görüyor ve önümüzdeki Ramazan'ın tablosuna bakabiliyor (bkz. Kararlar 3). Ramazan dışındayken ana ekran vakit odaklı normal görünümdedir.
5. **Selin, oruç tutmuyor.** Ramazan modunu Ayarlar'dan kapatıyor. Uygulama o yıl normal davranışa döner; ertesi Ramazan'da mod yeniden açılır (bkz. Kararlar 4).

## Gereksinimler

### Ramazan'ın tespiti
- **RM-FR-001** Ramazan aralığı (1 Ramazan – 29/30 Ramazan, Gregoryen yerel tarihlerle) cihazda belirlenir. Ağ erişimi yoktur (NFR-001).
- **RM-FR-002** Kaynak önceliği:
  1. **Gömülü takvim** `ramadan_tr.json`: Diyanet'in ilan ettiği başlangıç ve bitiş tarihleri, en az 5 yıl için (1448–1452 H). Her kayıt `source` ve `reviewed: true` taşır. Tarihler Diyanet'in resmi imsakiyesinden girilir; yıllık güncelleme uygulama sürümüyle gelir (Kararlar 7).
  2. Gömülü kayıt yoksa **`Calendar(identifier: .islamicUmmAlQura)`** ile hesaplanır. Bu durumda tarih "tahmini" olarak işaretlenir ve arayüzde belirtilir.
  `islamicTabular` kullanılmaz; yalnızca testlerde karşılaştırma için kullanılır. Kaynak ülkeye göre değil hesaplama yöntemine göre seçilir: yöntem Diyanet ise gömülü Diyanet tarihleri, değilse doğrudan Ümmü'l-Kura kullanılır; ülke tespiti gerekmez (Kararlar 8).
- **RM-FR-003** **1 gün sapma riski.** Diyanet'in tarihi, Ümmü'l-Kura'dan ±1 gün sapabilir. Bunun için:
  - Gömülü takvim her zaman hesaplamanın önüne geçer.
  - Kullanıcı Ayarlar'da başlangıcı **−1 / 0 / +1 gün** kaydırabilir. Bu ayar yalnızca o yılın Ramazan'ı için geçerlidir.
  - Tahmini tarih kullanılıyorsa ana ekranda ve imsakiyede "Tarihler tahminidir" notu gösterilir.
- **RM-FR-004** Mod, aralığın ilk gününün **00:00**'ında açılır (ilk sahur bu gece). Son günün iftarından sonra, bayram arifesi gecesinde, geri sayımlar durur. Mod son günün 23:59'unda kapanır.
- **RM-FR-005** Kullanıcı modu Ayarlar → "Ramazan" ekranından kapatabilir (varsayılan: açık). Kapatma kararı o yılın Ramazan'ı için geçerlidir; sonraki yıl mod yeniden açılır (bkz. Kararlar 4).

### İmsakiye
- **RM-FR-010** İmsakiye ekranı ayın tüm günlerini (29 ya da 30) tek bir listede gösterir. Sütunlar: Ramazan günü (1–30), Gregoryen tarih ("12 Şub Cum"), İmsak, Güneş, Öğle, İkindi, Akşam, Yatsı. İmsakiye satırı Ayarlar'da yalnızca Ramazan'a 30 gün kala ve Ramazan sürerken görünür (Kararlar 3).
- **RM-FR-011** **İmsak** ve **Akşam** sütunları vurgulanır (semibold + ink). Diğer sütunlar ikincil mürekkeple yazılır. Dar ekranda ve büyük Dynamic Type boyutlarında yalnızca gün, tarih, İmsak ve Akşam görünür; diğer vakitler satıra dokununca açılır.
- **RM-FR-012** Bugünün satırı, şu anki vakit göstergesiyle aynı 3pt accent çubukla işaretlenir. Geçmiş günler soluk gösterilir (opaklık 0.5). Ekran açıldığında liste bugüne kaydırılır.
- **RM-FR-013** Vakitler, kullanıcının yöntem ve ±dk düzeltme ayarlarıyla hesaplanır (FR-003). Tablonun altında yöntem ve şehir bir satırla yazılır: "Diyanet · İstanbul".
- **RM-FR-014** İmsakiye paylaşılabilir. İlk sürümde paylaşılan içerik düz metin tablodur; görsel (PNG) paylaşım sonraki sürümdedir (Kararlar 5).

### Sahur ve iftar geri sayımı
- **RM-FR-020** Mod etkinken ana ekranın kahraman alanı (UX-FR-020) Ramazan hedefini gösterir:
  - İmsak ile Akşam arası: "İftar" · Akşam saati · "2 sa 14 dk sonra".
  - Akşam'dan sonra, ertesi İmsak'a kadar: "Sahur sonu" · İmsak saati · kalan süre.
  - Son günün iftarından sonra: "Ramazan bayramınız mübarek olsun" (metin #39 onayına tabidir) ve normal "Sıradaki vakit" görünümü.
  6 vakitlik liste ve günün ayeti/hadisi yerinde kalır. Kahraman alanının altında "Ramazan'ın 12. günü" satırı ve "İmsakiye" bağlantısı bulunur.
- **RM-FR-021** Kalan süre UX-FR-010 biçimindedir: saniyesiz, dakikada bir güncellenir.
- **RM-FR-022** **Widget.** Mod etkinken "Sonraki vakit" widget ailesi (small, rectangular, inline, circular) Ramazan hedefini gösterir. Zaman çizelgesi her İmsak ve Akşam'da yeni giriş içerir. UX-FR-011 geçerlidir: birincil bilgi saattir ("İftar 18:42"), saniyeli sayaç yoktur. Circular widget, İmsak'tan Akşam'a (ya da Akşam'dan İmsak'a) ilerlemeyi gösterir.
- **RM-FR-023** **Live Activity.** Mod etkinken ve kullanıcı Live Activity'yi açmışsa (FR-043) etkinlik Ramazan hedefini gösterir: başlık "İftar" ya da "Sahur sonu", saat, kalan süre ve ilerleme çizgisi (UX-FR-035). Hedef geçince içerik bir sonraki hedefe döner.
  - Kısıt: Live Activity ağ olmadan yalnızca uygulama ön plandayken başlatılabilir (push-to-start sunucu gerektirir, Anayasa I). Etkinlik, uygulama açıldığında ya da `BGAppRefreshTask` çalıştığında güncellenir. Sistemin 8 saatlik etkin süre sınırına uyulur. Hedef saat `staleDate` olarak verilir.
- **RM-FR-024** Widget ve Live Activity'de "Ramazan'ın 12. günü" bilgisi yalnızca yer olan görünümlerde (small, medium, Live Activity kilit ekranı) gösterilir.

### Bildirimler
- **RM-FR-030** **İftar bildirimi** yeni bir bildirim değildir. Mod etkinken mevcut Akşam vakit bildiriminin metni değişir: başlık "İftar vakti", gövde "İstanbul · 18:42". Akşam bildirimi kapalıysa iftar bildirimi de gönderilmez; Ramazan ekranında bu durum bir satırla belirtilir.
- **RM-FR-031** **İmsak bildirimi** de mevcut bildirimin metnini değiştirir: başlık "İmsak vakti", gövde "Sahur sona erdi · 05:12" (metin #39 onayına tabidir).
- **RM-FR-032** **Sahur hatırlatması** yeni bir bildirim türüdür (`sahur`). İmsak'tan **30 / 45 / 60 / 90 dk** önce gelir (varsayılan: kapalı; ilk Ramazan gününde sorulur, bkz. RM-FR-036). AlarmKit sahur alarmı bu kapsamda değildir (Kararlar 2). Başlık "Sahur için 45 dakika kaldı", gövde "İmsak 05:12". `timeSensitive` düzeyindedir.
- **RM-FR-033** **64 sınırı (FR-022, FR-023).** Bütçe ve yedek bildirim kuralı değişmez. Ramazan bildirimleri aynı bütçeden düşer. Aynı anda düşenlerde öncelik sırası: vakit (İmsak/İftar dahil) > sahur hatırlatması > ön hatırlatma > ayet/hadis > yedek. Tarih önceliği her zaman önce gelir.
- **RM-FR-034** Ramazan sınırları plan ufku içindeyse (ay başı ya da sonu ufka düşüyorsa) her bildirim **kendi gününe göre** Ramazan metnini alır ya da almaz. Ramazan aralığı ya da kaydırma ayarı değiştiğinde plan yeniden kurulur (FR-024'e ek tetikleyici).
- **RM-FR-035** İmsak vaktinin kendi bildirimi varsayılan olarak kapalıdır (MVP'de İmsak isteğe bağlıdır). Sahur hatırlatması, İmsak bildiriminden bağımsız olarak açılabilir.
- **RM-FR-036** İlk Ramazan gününde, mod etkinken ana ekranda bir kez "Sahur hatırlatması ister misiniz?" sorulur (`sahurPromptShown`). "Evet" sahur hatırlatmasını 45 dakika önce olacak şekilde açar; ayar Ayarlar'dan değiştirilebilir. "Hayır" ayarı kapalı bırakır. Soru bir daha sorulmaz (Kararlar 2).

### Özel günler
- **RM-FR-040** Kadir Gecesi, arife ve bayram günleri yalnızca **bilgi satırı** olarak gösterilir: imsakiye tablosunda ve ana ekranda. **Bildirim gönderilmez.** Metinler #39 onayına bağlıdır; onaysız metin gösterilmez (RM-FR-050). Kadir Gecesi'nin 27. geceye sabitlenmesi de #39 incelemesinden geçer. Bayram tebrik satırı RM-FR-020'dedir (Kararlar 1).

### Metin ve dini içerik
- **RM-FR-050** Dini hassasiyet taşıyan bütün metinler, kullanıcıya gösterilmeden önce `reviewed: true` onayı alır ve #39'a eklenir (Anayasa III). Bunlar şunlardır:
  - "Sahur sona erdi" ifadesi ve İmsak ile sahur bitişinin eşitlenmesi (bazı kaynaklar temkin olarak İmsak'tan önce bitirmeyi önerir),
  - bayram tebriği,
  - "Ramazan'ın N. günü" ifadesi,
  - `ramadan_tr.json` içindeki tarihler ve kaynakları,
  - iftar/sahur duasının metni, kaynağı ve meali. Dua bu sürümde yoktur; #39 onayından sonra eklenir (Kararlar 6).
  Onaylanmamış metin yerine nötr metin gösterilir: "İmsak vakti", "Akşam vakti".
- **RM-FR-051** Metinler UX-FR-040 tonundadır: sakin, cümle düzeninde, "siz" hitabıyla. Ünlem işareti ve emoji kullanılmaz. Tüm metinler String Catalog'dadır.

### Görsel (kısa)
- **RM-FR-060** Yeni renk, kart ya da rozet eklenmez (UX-FR-002, UX-FR-003). Zemin, şu anki vaktin atmosferidir. Sahur dilimi imsak/yatsı atmosferine, iftar anı akşam atmosferine denk gelir. Hilal ya da fener illüstrasyonu kullanılmaz. İmsakiye, ayırıcı çizgili kartsız bir tablodur ve saatler `monospacedDigit` ile yazılır.

### Kalite
- **RM-NFR-001 Gizlilik.** Ramazan tespiti, imsakiye ve geri sayım tamamen cihazda çalışır. Ağ isteği, analitik ve yeni izin yoktur. App Privacy etiketi *Data Not Collected* olarak kalır (Anayasa I).
- **RM-NFR-002 Erişilebilirlik.**
  - VoiceOver kahraman alanını tek bir öğe olarak okur: "İftar, saat 18:42, 2 saat 14 dakika sonra".
  - İmsakiye satırları "Ramazan'ın 12. günü, 23 Şubat Salı, İmsak 05:12, İftar 18:42" diye okunur. Bugünün satırı "bugün" eki alır.
  - Dynamic Type `AX5`'te tablo kırpılmaz; RM-FR-011'deki dar düzene geçer.
  - Kontrast UX-NFR-001'e uyar. Vurgu yalnızca renkle değil, ağırlıkla da verilir.
  - "Hareketi azalt" açıksa mod geçişinde animasyon olmaz.
- **RM-NFR-003 Doğruluk.** İmsakiye saatleri, aynı gün için ana ekrandaki vakitlerle birebir aynıdır. Kaynak tek bir `PrayerSchedule`'dır. NFR-002 (±2 dk) geçerlidir.
- **RM-NFR-004 Performans.** 30 günlük imsakiye hesabı 50 ms'nin altında kalır (NFR-003).
- **RM-NFR-005** Yeni üçüncü parti bağımlılık eklenmez (Anayasa VI).

## Kabul kriterleri
- **AC-1 (RM-FR-002):** *Given* gömülü takvimde 1448 Ramazan'ı 2027-02-08 … 2027-03-09 (örnek tarih; Diyanet resmi kaynağıyla doğrulanır); *When* 2027-02-08 03:00 (Europe/Istanbul) sorgulanır; *Then* mod etkindir, gün 1'dir ve kaynak "gömülü"dür.
- **AC-2 (RM-FR-002, RM-FR-003):** *Given* gömülü kaydı olmayan bir yıl; *Then* aralık Ümmü'l-Kura'dan gelir ve `isEstimated == true` olur. *Given* +1 kaydırma; *Then* başlangıç ve bitiş birer gün ileri kayar.
- **AC-3 (RM-FR-003):** 1448–1452 yılları için Ümmü'l-Kura ile gömülü takvim arasındaki fark 1 günden büyük değildir. Fark varsa test bunu raporlar ama başarısız olmaz.
- **AC-4 (RM-FR-004):** Son günün Akşam'ından sonra hedef `nil` olur. Ertesi gün 00:00'da mod kapalıdır. İlk günden önceki akşam mod kapalıdır.
- **AC-5 (RM-FR-020):** *Given* Ramazan günü; 04:00 → hedef "Sahur sonu"/İmsak, 12:00 → "İftar"/Akşam, 21:00 → ertesi günün İmsak'ı.
- **AC-6 (RM-FR-010, RM-NFR-003):** İmsakiye 29/30 satır üretir. Her satırın vakitleri `PrayerSchedule.days(...)` ile birebir aynıdır.
- **AC-7 (RM-FR-030…033):** *Given* 6 vakit açık, 15 dk hatırlatma, sahur 45 dk, ayet+hadis açık ve Ramazan içindeki 14 günlük ufuk; *Then* istek sayısı 64'tür, sonuncusu yedektir. Akşam bildirimlerinin başlığı "İftar vakti"dir. Bütçe 10 iken AC-3 (001) tarih önceliği korunur ve aynı anda düşenlerde sıra vakit > sahur > hatırlatma > içerik olur.
- **AC-8 (RM-FR-034):** Ufuk Ramazan'ın son gününü aşıyorsa, sınırdan sonraki Akşam bildirimi "Akşam vakti" başlığını taşır ve sahur bildirimi üretilmez.
- **AC-9 (RM-FR-050):** `reviewed == false` olan bir Ramazan metni hiçbir çıktıda görünmez; yerine nötr metin gelir.
- **AC-10:** `swift test` yeşil, `xcodebuild` BUILD SUCCEEDED (App + Widgets).
- **AC-11 (RM-NFR-002):** Simülatörde AX5 ve VoiceOver ile ana ekran ve imsakiye kontrol edilir. Ekran görüntüleri orkestratör tarafından gözden geçirilir.

## Kararlar (2026-12-07)
1. **Özel günler.** Kadir Gecesi, arife ve bayram yalnızca bilgi satırıdır (imsakiye ve ana ekran); bildirim gönderilmez. Metinler #39'a bağlıdır (RM-FR-040).
2. **Sahur hatırlatması.** Varsayılan kapalı. İlk Ramazan gününde ana ekranda bir kez "Sahur hatırlatması ister misiniz?" sorulur (RM-FR-036). AlarmKit sahur alarmı kapsam dışıdır; #22'ye bırakıldı.
3. **İmsakiye görünürlüğü.** Ayarlar'daki imsakiye ve "Ramazan" (sahur hatırlatması) satırları Ramazan'a 30 gün kala görünür olur, Ramazan bitince gizlenir (RM-FR-010, #120).
4. **Modu kapatma.** Kapatma yalnızca o yıl için geçerlidir (RM-FR-005).
5. **Paylaşım.** İlk sürümde düz metin; PNG paylaşımı sonraki sürüme bırakıldı (RM-FR-014).
6. **Dua.** İftar ve sahur duası bu sürümde yok; #39 onayından sonra eklenecek (RM-FR-050).
7. **Gömülü takvim.** Tarihler Diyanet'in resmi imsakiyesinden girilir ve `reviewed: true` ile onaylanır. Yıllık güncelleme uygulama sürümüyle gelir (RM-FR-002).
8. **Yurt dışı.** Hesaplama yöntemi Diyanet ise Diyanet tarihleri, değilse Ümmü'l-Kura (RM-FR-002).
9. **Issue kodu.** Doğru kimlik R-004. Görev tanımındaki hatalı kimlik düzeltildi.
