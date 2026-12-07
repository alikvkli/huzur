# Huzur — UI ve CX Denetimi

Tarih: 2026-12-07 · Kapsam: `App/Sources/Views/*`, `Widgets/Sources/*`, bildirim metinleri (`NotificationPlanner`), içerik (`content_tr.json`).

## 1. Neden "AI üretimi" görünüyor?

Tek tek ekranlar hatalı değil, ama hepsi aynı kalıptan çıkmış gibi duruyor:

| Belirti | Nerede | Etkisi |
|---|---|---|
| Her şey aynı kart: `secondarySystemGroupedBackground` + 20pt köşe + gri zemin | Ana ekranda 4 kart, onboarding'de 5 kart | Hiyerarşi yok; vakit, ayet ve ayarlar aynı ağırlıkta |
| Vurgu rengi her yerde | İkon, sayaç, çip, çerçeve, satır zemini, paylaş butonu, "Şu an" etiketi | Her şey vurgulu, yani hiçbir şey vurgulu değil |
| Her etiketin başında bir SF Symbol | `Label(...)` neredeyse her metinde; logo yerine `moon.stars.fill` | "İkon çorbası"; marka kimliği yok |
| Başlık-değer gösterge paneli kalıbı | "Sonraki Vakit" / "Kalan Süre" küçük başlıklar | Bir fintech panosu gibi; bir ibadet uygulamasının sükûneti yok |
| Saniye saniye akan sayaç (`style: .timer`) | Ana ekran, tüm widget'lar, Live Activity, Dynamic Island | Ürünün adı "Huzur" ama ekran sürekli acele ettiriyor |
| Aynı bilgi tekrar ediyor | Konum hem toolbar'da hem kartta; "Diyanet" çipi her açılışta | Gürültü; kullanıcıların %95'i yöntemi değiştirmez |
| Kapsül çipler ve rozetler | "Şu an", "Diyanet", "-10dk 🔔" | Şablon UI hissi |
| Ayet ve hadis de sıradan bir kart | `DailyContentCard` | Kutsal metin, ayar satırıyla aynı tipografide |

## 2. Ekran ekran bulgular

### Ana ekran (`HomeView`)
- **Kahraman alanı yok.** Açılışta en önemli soru "Sıradaki vakit ne, ne kadar kaldı?". Cevabı küçük başlıklar, çip ve konum etiketi arasında kayboluyor.
- **Sayaç:** `1:23:45` biçimi yerine sakin bir göreli ifade kullanılmalı ("1 sa 23 dk sonra"). Saniyeler yalnızca son 1 dakikada gösterilebilir.
- **Vakit listesi:** Her satırda ikon, ad, çip, zil, "-10dk" ve saat var; satır başına 6 öğe. Bildirim durumu bu ekranın işi değil, Ayarlar'a taşınmalı.
- **Ayet/hadis:** Kart yerine tipografik bir bölüm olmalı: serif yazı tipi (New York), bol boşluk, künye altta. Paylaş düğmesi metnin altında, sade bir aksiyon olarak durmalı.
- **Boş durum:** `ContentUnavailableView` doğru, ama şehir seçme düğmesi yok; kullanıcı toolbar'ı bulmak zorunda.

### Onboarding (`OnboardingView`)
- **İzin sırası:** Bildirim izni, değer gösterilmeden isteniyor. Ayrıca "Devam Et" düğmesi izni sessizce yeniden istiyor; kullanıcı beklemediği bir sistem diyaloğuyla karşılaşıyor.
- **Numaralı adımlar** ("1. Konumunuzu Belirleyin") tek ekranda form gibi duruyor. Ya iki ayrı adım ya da tek ve net bir eylem olmalı.
- **Çıkmaz:** İzin reddedilmişse "Bildirim İzni Kapalı (Ayarlar'dan Açılabilir)" yazan bir düğme gösteriliyor ama düğme devre dışı. Ayarlar'a götüren bir eylem olmalı.
- **Kaybolan geri bildirim:** "Konumumu Kullan" düğmesiyle "Seçilen konum" kutusu aynı görsel ağırlıkta, seçimin gerçekleştiği fark edilmiyor.

### Ayarlar (`SettingsView`)
- **7 bölüm, düz bir liste.** Bölümler kullanıcının zihinsel modeline göre değil, mühendislik modeline göre kurulmuş ("Manuel Temkin / Düzeltme", "Sistem ve Güvenilirlik").
- **Gelişmiş ayarlar ön planda:** Hesaplama yöntemi, ikindi ve dakika düzeltmeleri "Gelişmiş" altında toplanmalı.
- **Bildirim Sağlığı:** İçinde "64 bekleyen bildirim" gibi sistem jargonu var. Kullanıcıya tek cümle yeter: "Bildirimler 14 Aralık'a kadar planlı ✓".

### Widget'lar
- **Ayet kesiliyor:** Orta widget'ta `lineLimit(2)`, kilit ekranında `lineLimit(3)` var. Mevcut içeriğin bir kısmı 95–196 karakter, yani **ayet cümle ortasında kesiliyor**. Kutsal metin için bu bir içerik bütünlüğü sorunu. Widget'ta yalnızca sığan içerik gösterilmeli (uzunluk filtresi ya da `short` alanı).
- **Dairesel kilit ekranı:** İkon, ad ve sayaç 10pt'de üst üste duruyor; okunmuyor. Bunun yerine sonraki vakte ilerleme gösteren bir `Gauge` ve ortada vakit adı kullanılmalı.
- **Küçük widget:** 5 dikey öğe var (konum, ikon+ad, saat, sayaç). Bir tanesi büyük olmalı: vakit adı ve saati. Kalan süre ikincil kalmalı.
- **Orta widget:** 6 vakit 10–11pt'de sıkışmış, ayetle yer kavgası yapıyor. Ayrı iki widget daha iyi olur: "Bugünün vakitleri" ve "Günün ayeti".
- **Zemin:** `.fill.tertiary` gri ve kimliksiz. Markaya ait sakin bir zemin rengi kullanılmalı.
- **Boş durum metinleri:** Aynı durum için 5 farklı cümle var (bkz. §3).

### Live Activity / Dynamic Island
- Compact görünümde vakit adı ve saniyeli sayaç birlikte. Saat ("Öğle 12:34") ya da dakika cinsinden kalan süre yeterli.
- Kilit ekranında ilerleme çubuğu, sayaç ve ayet aynı anda var. Fazla. Ayet kaldırılabilir; zaten widget'ta gösteriliyor.

## 3. CX: metin ve içerik denetimi

### 3.1 Genel ton
- **Title Case kullanılıyor** ("Bugünün Vakitleri", "Bildirim Planını Şimdi Yenile"). Türkçe arayüzde cümle düzeni (sentence case) doğal olandır; Title Case çeviri ya da makine üretimi gibi okunuyor.
- **Ton karışık:** Kimi yerde pazarlama dili ("kaçmayan ezan bildirimleri"), kimi yerde teknik dil ("64 bekleyen bildirim", "Live Activity"). Hedef ses: **sakin, saygılı, kısa, "siz" hitaplı.**
- **"dk" ve "dakika" karışık;** "-10dk" boşluksuz yazılmış. Kural: dar alanda "10 dk", cümle içinde "10 dakika".

### 3.2 Hassas ifadeler (öncelikli düzeltme)
| Mevcut | Sorun | Öneri |
|---|---|---|
| "günün **doğrulanmış** ayetini" | Ayet "doğrulanmaz"; doğrulanan meal ve künyedir. Dindar kullanıcı için rahatsız edici olabilir. | "Günün ayeti, meali ve künyesiyle" |
| "İkindi Vakti (Mezhep)": "Standart (Asr-ı evvel)" / "Hanefi (Asr-ı sani)" | Türkiye'deki Hanefi kullanıcı "Hanefi"yi seçip **Diyanet takviminden sapar**; Diyanet asr-ı evveli kullanır. | "İkindi hesabı": "Asr-ı evvel (Diyanet)" / "Asr-ı sânî". Açıklamada Diyanet'in asr-ı evveli kullandığı belirtilmeli. |
| "Güneş doğdu. Kerahat vakti başladı." | Doğru, ama süre belirtilmediği için endişe yaratabilir. Kerahat konusu R-006 ile ayrıca ele alınacak. | "Güneş doğdu (07:12). Kerahat vakti yaklaşık 45 dakika sürer." **Dini içerik incelemesi gerekli** |
| Ayet künyesi "Bakara 2:286" | İngilizce/akademik biçim; Türkiye'de alışılmış biçim "Bakara, 2/286" | "Bakara Sûresi, 286" ya da "Bakara 2/286". **Q-001 ile birlikte karar verilmeli** |
| Meal kaynağı belirtilmiyor | Kullanıcı hangi meali okuduğunu bilmiyor (güven ve lisans meselesi) | Künye satırına ya da ayrıntı ekranına "Meal: …" eklenmeli (Q-001'e bağlı) |

### 3.3 Mikro metin önerileri
| Yer | Mevcut | Öneri |
|---|---|---|
| Onboarding başlık | Huzur'a Hoş Geldiniz | Vakitleriniz, sakin ve reklamsız. |
| Onboarding alt metin | Diyanet uyumlu namaz vakitleri, kaçmayan ezan bildirimleri ve her gün doğrulanmış bir ayet ile hadis. | Diyanet hesabıyla namaz vakitleri, vakit girince bildirim ve her gün bir ayet ile hadis. |
| Gizlilik | Reklamsız ve Takipsiz | Reklam yok, takip yok. Konumunuz telefonunuzdan çıkmaz. |
| Konum | Şehir Seç (Konum İzni Olmadan) | Şehir listesinden seçin |
| Konum | Konumumu Kullan | Bulunduğum yeri kullan |
| Bildirim reddedilmiş | Bildirim İzni Kapalı (Ayarlar'dan Açılabilir) [pasif] | Bildirimler kapalı · **Ayarlar'da aç** [eylem] |
| Ana ekran | Sonraki Vakit / Kalan Süre | *(başlık yok)* **Öğle** 12:34 · 1 sa 12 dk sonra |
| Ana ekran | Bugünün Vakitleri | *(başlık yok; tarih + hicri tarih)* |
| Ana ekran rozet | Şu an | *(rozet yok; satır vurgusu yeterli)* |
| Ayarlar | Manuel Temkin / Düzeltme · Dakika Düzeltmeleri (±30 dk) | Gelişmiş › Vakitlere dakika ekle/çıkar |
| Ayarlar | Canlı Etkinlik (Live Activity) | Canlı Etkinlik |
| Ayarlar | Zaman Duyarlı (Time Sensitive) | Zamana Duyarlı (iOS'taki Türkçe adı) |
| Ayarlar | Bildirim Sağlığı | Bildirimler çalışıyor mu? |
| Bildirim başlık/gövde | **Öğle Vakti** / Öğle vakti girdi (12:34). | **Öğle vakti** / İstanbul · 12:34 |
| Hatırlatma | **Öğle yaklaşıyor** / Öğle vaktine 15 dakika kaldı (12:34). | **Öğle'ye 15 dakika** / İstanbul · 12:34'te |
| Yedek bildirim | Vakit bildirimleri durmak üzere | Bildirimlerin sürmesi için Huzur'u bir kez açın |
| Widget boş durum (5 farklı metin) | Konum seçin / Huzur · Konum Seçin / Konum seçmek için uygulamayı açın. / Vakitler için şehir seçin. / Altı vakti görmek için uygulamadan şehir seçin. | Tek metin: **"Şehrinizi seçmek için dokunun"** (inline: "Şehir seçin") |
| Widget galeri | Vakitler ve Günün Ayeti · "…doğrulanmış ayetini…" | Günün ayeti · "Her gün bir ayet, meali ve künyesiyle." |

### 3.4 İçerik
- **Uzunluk dağılımı:** 28 öğeden 8'i 95 karakterden uzun, h014 196 karakter. Widget ve bildirim için `short` (≤ 90 karakter) işareti ya da kısaltılmış, onaylı bir `excerpt` alanı gerekli. Otomatik kesme yapılmamalı.
- **Bağlam:** Bazı ayetler ("Öyleyse yalnız beni anın…") bağlamsız okunduğunda eksik kalıyor. Havuz genişletilirken (T-041) "tek başına anlamlı mı?" ölçütü eklenmeli.
- **Tekrar:** Bildirim, ana ekran ve widget aynı gün aynı ayeti gösteriyor. Bu bir tutarlılık, iyi. Ama paylaşım metnindeki "Huzur" imzası reklam gibi durabilir; App Store linki olmadan kaldırılmalı ya da sadeleştirilmeli.

## 4. Önerilen tasarım ilkeleri
1. **Tek kahraman:** Her ekranda ve widget'ta tek bir büyük bilgi olsun.
2. **Renk bir anlam taşısın:** Vurgu rengi yalnızca "şu anki vakit" için kullanılmalı. Diğer her şey mürekkep tonlarında kalmalı.
3. **Sakin zaman:** Varsayılan olarak saniye gösterilmemeli; göreli ifade ("12 dk sonra") kullanılmalı.
4. **Kutsal metne saygı:** Serif yazı tipi, kesilmeyen metin, künye ve meal kaynağı her zaman görünür olmalı.
5. **Kart yerine boşluk ve tipografi:** Gruplama, kutularla değil aralık ve hizalamayla yapılmalı.
6. **Sentence case ve tek ses:** Sakin, saygılı ve kısa olmalı.

## Onboarding metinleri — CX değerlendirmesi (2026-12-07, rev. 2)

Hoş geldiniz ekranı kaldırıldı. Kullanıcı uygulamayı zaten indirmiş olduğu için değer önerisi tekrarına gerek yok; ilk ekran doğrudan bir sonuç üretiyor (vakitler). Akış artık iki adım: konum ve bildirim.

| Eski | Sorun | Yeni |
|---|---|---|
| "Vakitleri nereye göre hesaplayalım?" | Soyut; kullanıcıdan ne istendiği belli değil | "Hangi şehirdesiniz?" |
| "Konumunuz yalnızca bu cihazda kullanılır." | "Cihazda kullanılır" teknik bir ifade; asıl kaygı olan "bir yere gidiyor mu?" sorusunu yanıtlamıyor | "Konumunuz yalnızca vakitleri hesaplamak için kullanılır, hiçbir yere gönderilmez." |
| (şehir seçilince değişmiyordu) | Seçimin işe yaradığına dair geri bildirim yok | Başlık "Vakitleriniz hazır"; gövde "Bugünün vakitleri Ankara için hesaplandı. Başka bir şehirdeyseniz değiştirebilirsiniz." |
| "Bulunduğum yeri kullan" / "Şehir listesinden seçin" | İki düğmede farklı kip ve hitap | "Konumumu kullan" / "Şehri listeden seç" |
| "Vakit bildirimleri Odak modundayken de gelir." | Kullanıcıların çoğu "Odak" adını bilmiyor; bildirimin ne olduğu söylenmiyor | "Her vakit girdiğinde kısa bir bildirim gönderelim. Rahatsız Etmeyin açıkken de ulaşır; istediğiniz zaman kapatabilirsiniz." |
| "Bildirimler kapalı. İsterseniz Ayarlar'dan açabilirsiniz." | Hangi "Ayarlar" kastediliyor (uygulama mı, telefon mu)? | "Bildirimler şu an kapalı. Açmak isterseniz telefonunuzun Ayarlar uygulamasından açabilirsiniz." / düğme "Ayarlar'ı aç" |

Kaldırılan ekrandaki jargon ("çevrimdışı", "meali ve künyesiyle") artık onboarding'de yer almıyor. Bu kavramlar gerekirse ilgili ekranlarda bağlamıyla anlatılmalı.
