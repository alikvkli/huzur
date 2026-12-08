# Spec 006: Alarm olarak çalan ezan vakti (AlarmKit, iOS 26+)

Issue: #22 (T-043, FR-026) · İlgili: `specs/001-mvp` FR-020…FR-025 (bildirim planlayıcı)

## Neden
Telefon sessizdeyken ya da Odak modu açıkken vakit bildirimi sessiz kalabiliyor. Bazı kullanıcılar (özellikle sabah namazı için) vaktin kaçmamasını, saat alarmı gibi çalmasını istiyor. iOS 26 ile gelen AlarmKit, sessiz modu ve Odak'ı delen tam ekran alarm kurmaya izin verir.

## Kullanıcı senaryoları
1. **Ahmet, sabah.** Telefonu gece sessizde. Ayarlar → Bildirimler → İmsak'ta "Alarm olarak çal"ı açıyor; ilk açışta iOS alarm izni soruyor. İmsak vaktinde telefon alarm gibi çalıyor; ayrıca bir bildirim gelmiyor.
2. **Elif, izin vermedi.** İzin penceresinde "İzin Verme"yi seçiyor. Anahtar kapalı kalıyor ve altında ne olduğunu ve ne yapması gerektiğini anlatan tek cümle görünüyor.
3. **Eski iOS.** iOS 18–25 cihazlarda seçenek hiç görünmez; davranış değişmez.

## Gereksinimler
- **AK-FR-001** Seçenek yalnızca iOS 26+ cihazlarda, vakit detay ekranında (Ayarlar → Bildirimler → vakit) görünür. Vakit bildirimi kapalıysa seçenek pasiftir.
- **AK-FR-002** Seçenek vakit başınadır ve varsayılanı kapalıdır. Tercih cihazda (uygulama grubu `UserDefaults`) saklanır; `HuzurKit` modeli değişmez.
- **AK-FR-003** İlk açışta AlarmKit izni istenir. İzin yoksa anahtar kapalı kalır ve şu açıklama gösterilir: "Alarm izni verilmedi. Ayarlar'da Huzur için Alarmlar'ı açıp yeniden deneyin."
- **AK-FR-004** Alarm açık bir vaktin `prayer` türündeki girişi **yalnızca** alarm olarak kurulur; aynı giriş için bildirim kurulmaz (çift çalma yok). Hatırlatma (`reminder`), sahur ve günlük içerik bildirimleri değişmez.
- **AK-FR-005** Alarm adedi sınırlıdır: en yakın tarihli en çok `PrayerAlarmPlan.alarmBudget` (12) giriş alarm olur. Bütçeyi aşan, kurulamayan (`maximumLimitReached` ya da başka hata) ya da izin geri alınmış girişler normal vakit bildirimine düşer; hiçbir vakit kaçmaz (Anayasa II).
- **AK-FR-006** Her yeniden planlamada uygulamanın önceki alarmları silinir ve plan yeniden kurulur (idempotent).
- **AK-FR-007** Alarm sesi: vaktin sesi "Ezan" ise ezan sesi, diğer durumlarda sistem alarm sesi.
- **AK-NFR-001** Ağ erişimi yok; yeni SDK yok (Anayasa I).

## Kabul kriterleri
- **AC-1** iOS 26 simülatöründe vakit detayında "Alarm olarak çal" satırı görünür; iOS 18 hedefi derlenir.
- **AC-2** Alarm açık vakitte bildirim listesinde o vaktin `prayer` girişi yer almaz (`PrayerAlarmPlan.split`).
- **AC-3** Bütçeyi aşan girişler bildirim listesine geri döner.
- **AC-4** Gerçek cihazda sessiz modda alarm çalar (elle doğrulanır).
