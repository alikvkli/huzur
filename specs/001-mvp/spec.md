# Özellik Spec'i: 001 — Huzur MVP

- **Durum:** Onaylanmayı bekliyor
- **Girdi:** `docs/research/rakip-analizi.md`
- **Platform:** iOS 18+ (AlarmKit özellikleri iOS 26+), iPhone

## 1. Problem
Mevcut namaz uygulamaları (a) reklamlarla güveni zedeliyor, (b) iOS'ta birkaç gün sonra ezan bildirimini kaçırıyor, (c) Diyanet vakitleriyle uyuşmuyor. Kullanıcı, telefonuna bakınca (kilit ekranı / bildirim paneli) hem sonraki vakti hem de günün ayet/hadisini görmek istiyor.

## 2. Kullanıcı Hikâyeleri

| ID | Hikâye | Öncelik |
|---|---|---|
| US-1 | Kullanıcı olarak bulunduğum yerin namaz vakitlerini Diyanet'le uyumlu görmek istiyorum ki camiyle aynı vakitte namaz kılayım. | P1 |
| US-2 | Uygulamayı günlerce açmasam bile her vakit girdiğinde bildirim almak istiyorum. | P1 |
| US-3 | Vakitten X dakika önce hatırlatma almak istiyorum ki hazırlanabileyim. | P1 |
| US-4 | Her gün bildirim panelinde bir ayet ve bir hadis görmek istiyorum. | P1 |
| US-5 | Kilit ekranında sonraki vakti ve kalan süreyi görmek istiyorum. | P1 |
| US-6 | Live Activity ile sonraki vakte geri sayımı ve günün ayetini kilit ekranı/Dynamic Island'da görmek istiyorum. | P2 |
| US-7 | Konum izni vermeden şehir seçerek kullanmak istiyorum. | P1 |
| US-8 | Hesaplama yöntemini, ikindi mezhebini ve vakit başına dakika düzeltmesini ayarlamak istiyorum. | P2 |
| US-9 | Bildirimlerin neden gelmediğini anlayabileceğim bir "bildirim sağlığı" ekranı istiyorum. | P2 |
| US-10 | Ayet/hadisi paylaşmak ve favorilere eklemek istiyorum. | P3 |

## 3. Fonksiyonel Gereksinimler (EARS formatı)

### Vakit hesabı
- **FR-001** Sistem, verilen koordinat, tarih ve saat dilimi için İmsak, Güneş, Öğle, İkindi, Akşam, Yatsı vakitlerini **cihaz üzerinde** hesaplamalıdır.
- **FR-002** Varsayılan yöntem *Diyanet (Türkiye)* olmalıdır: İmsak 18°, Yatsı 17°, ikindi gölge katsayısı 1, temkin: Güneş −7, Öğle +5, İkindi +4, Akşam +7 dakika.
- **FR-003** Kullanıcı yöntem (Diyanet, MWL, ISNA, Ümmü'l-Kura, Mısır), ikindi (Standart/Hanefi) ve her vakit için ±30 dk düzeltme seçebilmelidir.
- **FR-004** Yüksek enlemlerde (güneşin açıya ulaşmadığı geceler) sistem "gecenin yedide biri" kuralıyla vakit üretmeli, asla `nil` vakit göstermemelidir.
- **FR-005** Vakitler dakikaya yuvarlanarak gösterilmelidir (saniye kesilir, 30+ sn yukarı yuvarlanır).

### Konum
- **FR-010** Kullanıcı ilk açılışta "Konumumu kullan" veya "Şehir seç" seçebilmelidir.
- **FR-011** Konum izni verildiğinde, konum 5 km'den fazla değiştiğinde vakitler ve bildirimler yeniden planlanmalıdır (significant-change).
- **FR-012** Konum yalnızca cihazda saklanmalı, ağ üzerinden gönderilmemelidir.

### Bildirimler
- **FR-020** Sistem, her etkin vakit için vakit girdiği anda yerel bildirim planlamalıdır.
- **FR-021** Kullanıcı her vakit için ayrı ayrı: bildirim açık/kapalı, ön hatırlatma (0/5/10/15/30/45 dk), ses (ezan kesiti / sistem / sessiz) seçebilmelidir.
- **FR-022** Planlayıcı toplam bekleyen bildirimi **en fazla 64** tutmalı; bunun 1'ini "Bildirimlerin devamı için uygulamayı açın" yedek bildirimine ayırmalıdır. Yedek bildirim, planlanan son bildirimden sonra gelecek şekilde konumlanmalıdır.
- **FR-023** Bütçe aşıldığında öncelik sırası: (1) en yakın tarihli vakit bildirimleri, (2) ön hatırlatmalar, (3) günlük ayet/hadis bildirimleri. Daha yakın tarihli bildirim her zaman daha uzak tarihliye tercih edilmelidir.
- **FR-024** Sistem, uygulama ön plana geldiğinde, `BGAppRefreshTask` çalıştığında, ayar/konum değiştiğinde ve saat dilimi/gün değiştiğinde planı yeniden oluşturmalıdır.
- **FR-025** Vakit bildirimleri `timeSensitive` kesinti seviyesinde gönderilmelidir (Odak modunu delebilmesi için).
- **FR-026** iOS 26+ cihazlarda kullanıcı isterse vakit girişi AlarmKit alarmı olarak kurulabilmelidir (sessiz modu deler). *(P2)*

### Ayet & Hadis (bildirim paneli)
- **FR-030** Sistem her gün için bir ayet ve bir hadis seçmelidir; seçim deterministik olmalı (aynı gün, aynı cihazda aynı içerik) ve 365 gün içinde içerik havuzu yettiği sürece tekrar etmemelidir.
- **FR-031** Kullanıcı günlük ayet ve hadis bildirimi saatlerini ayrı ayrı seçebilmelidir (varsayılan: ayet 08:00, hadis 20:00).
- **FR-032** Bildirim içeriği: başlık ("Günün Ayeti"/"Günün Hadisi"), metin, künye (ör. "Bakara 2:286", "Buhârî, Îmân 4"). Uzun metin bildirim genişletildiğinde tam görünmelidir.
- **FR-033** Yalnızca `reviewed == true` içerik gösterilmelidir.
- **FR-034** Kullanıcı ayet/hadisi paylaşabilmeli ve favorilere ekleyebilmelidir. *(P3)*

### Widget & Live Activity
- **FR-040** Kilit ekranı widget'ları: `accessoryInline` (sonraki vakit + saat), `accessoryCircular` (kalan süre), `accessoryRectangular` (sonraki vakit + geri sayım).
- **FR-041** Ana ekran widget'ları: `systemSmall` (sonraki vakit + geri sayım), `systemMedium` (6 vakit + günün ayeti).
- **FR-042** Widget zaman çizelgesi her vakit geçişinde yeni giriş içermeli, geri sayım `Text(date, style: .timer)` ile sistem tarafından canlı tutulmalıdır (eskime olmamalı).
- **FR-043** Live Activity: sonraki vakit adı, saati, geri sayım ve günün ayetinin kısa hali; kilit ekranı, bildirim merkezi ve Dynamic Island'da görünür. Kullanıcı açar/kapatır. *(P2)*

### Bildirim sağlığı
- **FR-050** Ayarlar'da: bildirim izni durumu, bekleyen bildirim sayısı, planın kapsadığı son tarih, arka plan yenilemenin açık olup olmadığı gösterilmelidir. *(P2)*

## 4. Fonksiyonel Olmayan Gereksinimler
- **NFR-001** Uygulama reklam/analitik SDK içermez; ağ erişimi MVP'de yoktur.
- **NFR-002** Diyanet yönteminde hesaplanan vakitler, Diyanet takvimiyle Türkiye il merkezlerinde **±2 dk** içinde olmalıdır.
- **NFR-003** Soğuk açılış < 1 sn; vakit + plan hesabı < 50 ms.
- **NFR-004** Çevrimdışı tam işlev.
- **NFR-005** VoiceOver etiketleri, Dynamic Type, koyu mod.

## 5. Kabul Kriterleri (Given/When/Then)
- **AC-1 (FR-002, NFR-002):** *Given* İstanbul (41.0082, 28.9784), 21 Haziran, Europe/Istanbul; *When* astronomik gün doğumu hesaplanır; *Then* 05:32 ±2 dk olmalı ve Diyanet "Güneş" vakti bundan 7 dk önce olmalıdır.
- **AC-2 (FR-022):** *Given* 6 vakit açık, 15 dk ön hatırlatma açık, ayet+hadis açık; *When* plan 30 gün için oluşturulur; *Then* istek sayısı = 64, en sonuncusu yedek bildirimdir ve tüm vakit bildirimleri tarih sırasıyla kesintisizdir.
- **AC-3 (FR-023):** *Given* bütçe 10; *Then* plana giren bildirimlerin en geç tarihlisi, plana girmeyen bildirimlerin en erken tarihlisinden önce olmalıdır (tarih önceliği), aynı anda ise vakit > hatırlatma > içerik.
- **AC-4 (FR-030):** *Given* 400 öğelik havuz; *When* 365 ardışık gün için seçim yapılır; *Then* tekrar olmaz ve aynı gün için iki çağrı aynı sonucu verir.
- **AC-5 (FR-004):** *Given* Oslo (59.91, 10.75) ve Tromsø (69.65, 18.96; kutup günü/gecesi), 21 Haziran ve 21 Aralık; *Then* 6 vaktin tamamı üretilir ve kronolojik sıradadır. Kutup bölgesinde güneş doğmuyor/batmıyorsa 65° "en yakın enlem" yöntemi uygulanır.
- **AC-6 (FR-033):** `reviewed == false` olan öğe hiçbir zaman seçilmez.

## 6. Kapsam Dışı (MVP)
Kur'an okuyucu, kıble pusulası, zikirmatik, kaza takibi, Apple Watch, hesap/senkronizasyon, sunucu push. (Faz 2 yol haritasında.)

## 7. Açık Sorular
- [ ] Meal metni kaynağı ve lisansı (Diyanet meali telif durumu) — içerik onayı kim verecek?
- [ ] Ezan ses kesitlerinin kaynağı/lisansı.
- [ ] Gelir modeli: tamamen ücretsiz mi, "destekçi" tek seferlik bağış (IAP) mı?
