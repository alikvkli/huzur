# Rakip Analizi ve Kullanıcı İhtiyaçları (Deep Dive)

> Tarih: 2026-12-07 · Kapsam: iOS App Store'daki namaz vakti / ayet-hadis uygulamaları, kullanıcı yorumları, şikâyet platformları, Apple geliştirici forumları.

## 1. İncelenen Uygulamalar

| Uygulama | Konum | Güçlü yan | Zayıf yan (yorumlardan) | Gelir modeli |
|---|---|---|---|---|
| **Muslim Pro** | Global lider (100M+ indirme) | Her şey bir arada (Kur'an, kıble, takvim, topluluk) | Yoğun reklam (ezan anında video reklam), şişkinlik, 2020 konum verisi satışı skandalı, iOS'ta ezan birkaç gün sonra susuyor | Reklam + abonelik (~$34.99/yıl) |
| **Athan (IslamicFinder)** | Global | Geniş yöntem desteği | Ezan için açınca reklam, widget donması/eskimesi, yanlış varsayılan yöntem | Reklam + abonelik |
| **Pillars** | Global, gizlilik odaklı | Reklamsız, kilit ekranı widget, namaz takibi | Küçük içerik kütüphanesi, bazı özellikler ücretli | Freemium |
| **Prayer Times: Muslim Athan Pro / Namaz Vakti: Ezan Ramazan Pro** | TR + global | 4.7★, kilit/ana ekran widget, watchOS | Abonelik fiyatları yüksek | Abonelik |
| **Ezan Vakti Pro** | Türkiye | Diyanet uyumlu vakitler, kerahat uyarısı, kilit ekranı widget | **Müstehcen, faiz/kumar reklamları** (Şikayetvar'da çok sayıda şikâyet), "ücretli sürüm = reklamsız" güven kaybı | Reklam + abonelik |
| **Vakit: Prayer Times Widget** | Yeni, TR geliştirici | Dynamic Island, günlük ayet/esma/hadis widget'ları, iOS 26 AlarmKit ile sessizi delen ezan | Küçük kullanıcı tabanı, bildirim zamanlayıcıda pil/takılma hataları (sürüm notları) | Freemium, reklamsız |
| **forislam / Namaz Vakitleri: Diyanet** | Türkiye | Reklamsız, Diyanet uyumlu | Sade, içerik zayıf | Ücretsiz |

## 2. Kullanıcı Şikâyetleri — Öncelik Sırasıyla

1. **Reklamlar (en çok dile getirilen)** — Dini bir uygulamada tam ekran video, ezan anında reklam, *müstehcen / faiz / kumar* reklamları. Kullanıcılar bunu **güven ihlali** olarak görüyor ve uygulamayı siliyor.
2. **Ezan bildirimi güvenilmezliği** — iOS'ta "birkaç gün sonra ezan gelmiyor" (Muslim Pro destek sayfası bunu resmen kabul ediyor: bildirimler uygulama her açıldığında 10 günlüğüne planlanıyor; açılmazsa duruyor). Kök neden: iOS'ta uygulama başına **en fazla 64 bekleyen yerel bildirim** sınırı.
3. **Vakit sapmaları** — Camiden/Diyanet'ten farklı vakit: yanlış hesaplama yöntemi, ikindi (Hanefi/Şafii) ayarı, temkin dakikalarının uygulanmaması, konum hatası.
4. **Gizlilik** — Konum verisinin satılması korkusu (Muslim Pro 2020). Kullanıcılar "hesap yok, takip yok" vaadini ödüllendiriyor.
5. **Ücret duvarı** — Meal, kıraat, tefsir gibi temel içeriğin aboneliğe kilitlenmesi.
6. **Şişkinlik** — Topluluk akışı, alışveriş, helal mekân vb. ana amacı gölgeliyor; uygulama ağırlaşıyor.
7. **Widget'ların eskimesi** — Widget'ta görünen vakit/geri sayımın güncellenmemesi.
8. **Ezan sesi** — iOS bildirim sesi 30 sn ile sınırlı; tam ezan çalınamıyor; sessiz moddayken duyulmuyor.

## 3. Kullanıcıların Ödüllendirdiği / Talep Ettiği Özellikler

- Reklamsız deneyim ve şeffaf gelir modeli
- **Diyanet uyumlu** vakitler + manuel yöntem/ikindi/dakika düzeltme ayarları
- Kilit ekranında **sonraki vakit + geri sayım** (widget, Live Activity, Dynamic Island)
- **Günlük ayet ve hadis** — kilit ekranında/bildirim panelinde bakınca görülebilmesi
- Vakitten **önce hatırlatma** (ör. 15 dk önce) + vakit girdiğinde ezan
- Kerahat vakti uyarısı, imsakiye/Ramazan modu (sahur–iftar sayacı)
- Kıble pusulası, zikirmatik, namaz takibi (kaza takibi)
- Çevrimdışı çalışma, hesap gerektirmeme

## 4. iOS Platform Kısıtları (Mimariyi Belirleyen Gerçekler)

| Kısıt | Etki | Çözümümüz |
|---|---|---|
| 64 bekleyen yerel bildirim sınırı (Apple mühendisi teyitli, aşılamaz) | 6 vakit × 10 gün = 60 → başka bildirime yer kalmaz | **Bütçeli bildirim planlayıcı**: önceliklendirme + `BGAppRefreshTask` ile her gün yeniden doldurma + son slotta "uygulamayı aç" yedek bildirimi |
| Bildirim sesi ≤ 30 sn | Tam ezan çalınamaz | 30 sn'lik kısa ezan kesitleri; iOS 26+ cihazlarda opsiyonel **AlarmKit** |
| Sessiz mod / Odak | Ezan duyulmaz | `timeSensitive` interruption level; iOS 26+ AlarmKit |
| "Bildirim panelinde içerik" | iOS'ta kalıcı bildirim yok | (a) Günlük ayet/hadis yerel bildirimleri, (b) **Live Activity** (kilit ekranı + bildirim merkezi + Dynamic Island), (c) kilit ekranı widget'ları |
| Uzaktan push maliyeti/sunucu | Vakit bildirimleri için sunucuya gerek yok | MVP'de **yerel bildirim**; sunucu push (APNs) yalnızca Faz 2'de Live Activity güncelleme ve içerik yenileme için |

## 5. Fırsat Alanı (Konumlandırma)

> **"Reklamsız, takipsiz, Diyanet uyumlu; ezanı hiç kaçırmayan ve kilit ekranında her gün bir ayet/hadis sunan sade namaz arkadaşı."**

Farklılaştırıcılar:
1. **Sıfır reklam, sıfır takip** (App Privacy etiketi: "Data Not Collected").
2. **Güvenilirlik garantisi**: 64 sınırını yöneten planlayıcı + arka plan yenileme + "bildirim sağlığı" ekranı.
3. **Bildirim panelinde ayet/hadis**: Live Activity + widget + günlük içerik bildirimi.
4. **Doğrulanmış içerik**: her ayet/hadis için sure:ayet veya kaynak (Buhârî, Müslim...) künyesi; yayından önce ilmi kontrol.

## Kaynaklar

- [Muslim Pro – App Store](https://apps.apple.com/us/app/muslim-pro-quran-prayer-times/id388389451)
- [Muslim Pro destek: iOS'ta ezan birkaç gün sonra duruyor](https://support.muslimpro.com/hc/en-us/articles/200664340-The-Adhan-notifications-have-stopped-working-after-a-few-days-iOS-only)
- [Muslim Pro – Trustpilot yorumları](https://pl.trustpilot.com/review/www.muslimpro.com)
- [Unstar: Muslim Pro, Quran Majeed, Athan, Pillars, Tarteel 1–3★ yorum analizi (2026)](https://unstar.app/blog/muslim-pro-quran-majeed-athan-pillars-tarteel-quran-prayer-apps-ranked-2026)
- [Şikayetvar: Ezan Vakti Pro müstehcen ve din dışı reklamlar](https://www.sikayetvar.com/ezan-vakti-pro/ezan-vakti-proda-mustehcen-ve-din-disi-reklamlar-goruntuleniyor)
- [Ezan Vakti Namaz Vakitleri Pro – App Store](https://apps.apple.com/app/id1372054007)
- [Pillars – App Store](https://apps.apple.com/us/app/-/id1559086853)
- [Vakit: Prayer Times Widget – App Store](https://apps.apple.com/app/id6748356813)
- [Prayer Times: Muslim Athan Pro – App Store](https://apps.apple.com/app/id1116413813)
- [Apple Developer Forums: 64 bildirim sınırı](https://developer.apple.com/forums/thread/811171) · [thread 765490](https://developer.apple.com/forums/thread/765490)
- [Apple Developer Forums: özel bildirim sesi süresi](https://developer.apple.com/forums/thread/66925)
- [Technopat: Diyanet temkin dakikaları ve çevrimdışı hesap doğruluğu](https://www.technopat.net/sosyal/mesaj/31269128/)
- [AwqatSalah – Diyanet resmi API istemcisi](https://github.com/besanur/AwqatSalah)
