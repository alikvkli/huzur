# Spec 018: Oturum kaydı (Session Replay)

**Issue** [#223](https://github.com/alikvkli/huzur/issues/223)

## Neden

Kullanıcıların uygulamada nerede takıldığını görmek ve hataları yeniden üretmek için ekran kaydı gerekir. Anonim sayaçlar bunu göstermez.

**Karar (proje sahibi, 2026-12-24):** Kayıt yayın sürümünde bulunur, varsayılan açıktır ve kullanıcı Ayarlar'dan kapatabilir. Anayasa Madde I buna göre değişmiştir.

## Gereksinimler ve kabul kriterleri

- FR-001 — Kayıt varsayılan açıktır. Kullanıcı ayrı seçim yapmadıysa "Anonim kullanım istatistiği" ayarını izler; istatistiği kapatmış kişi kaydedilmez.
- FR-002 — Ayarlar → Gizlilik → Kullanım istatistiği sayfasındaki "Uygulama iyileştirme verileri" bölümü kaydı kapatır ve gizlilik politikasına bağlanır. Ekran görüntüsü dahil neyin gönderildiği politikada yazar (proje sahibi kararı, 2026-12-27, #240). Kapatınca kayıt hemen durur, gönderilmemiş veri silinir ve seçim yeni açılışta korunur.
- FR-003 — Şehir adı ve kıble derecesi görüntü cihazdan çıkmadan örtülür (`replayMasked()`). Metin girişleri SDK tarafından örtülür. Namaz, kaza ve zikir ekranları örtülmez (proje sahibi kararı, 2026-12-27, #232). Oruç takibi ekranı görünürken kayıt tamamen durur (`replaySuspended()`, spec 019 KO-NFR-002).
- FR-004 — Menü, başlık, düğme ve açıklama yazıları okunur kalır. `maskAllText` ve `wireframeOnly` kullanılmaz.
- FR-005 — Kullanıcı kimliği, konum veya şehir gönderilmez; `identify` çağrılmaz (hesap yok).
  SDK'nın A/B testleri (`value`, `variant`) kullanılmaz: sunucuya kalıcı bir ziyaretçi numarası gönderirler (Anayasa I). `scripts/check-dependencies.sh` denetler.
- FR-006 — Düşük Veri ve Düşük Güç modunda kayıt yapılmaz. Testlerde kayıt başlamaz.
- FR-007 — Gizlilik politikası, App Store metni, gizlilik etiketi ve Hakkında ekranı kaydı doğru anlatır.
- FR-008 — Ayarlar'daki "Geri bildirim gönder" satırı SDK formunu açar. Form açılamazsa kısa bir mesaj ve Destek bağlantısı görünür (#232).
- FR-009 — İlk kurulum bitince `onboarding_completed` olayı bildirilir. Zikir ve kaza formları kaydedilince `formSent()` çağrılır; form analizi yazılan değeri göndermez (#232).
- NFR-001 — SDK yalnızca uygulama hedefine bağlanır ve yalnızca `SessionRecording.swift` tarafından import edilir.

## Bilinen sınırlar

- Vakit saatleri, kıble kadranı ve saat dilimi görünür; bunlardan bölge yaklaşık olarak çıkarılabilir.
- Dokunma konumları kaydedilir.
- `SessionReplay.stop()` geri bildirim cevaplarının anahtarlarını da siler. Kayıt askıya alınınca (oruç ekranı, Düşük Güç, Düşük Veri) ekibin panelden yazdığı cevap uygulamada görünmeyebilir.
- Hedef kitle kuralı olan anketler cihazda rastgele bir ziyaretçi numarası oluşturur; numara gönderilmez ama kayıt kapatılınca silinmez. Anketlerde hedef kitle kuralı kullanılmamalı.

## Yayından önce

- Güncellenen gizlilik politikası (`site`), namaz, kaza ve zikir ekranlarını örtmeyen sürümden önce yayında olmalı (#232).
- App Privacy etiketinde "Sensitive Info" işaretlenmeli mi, hukuk görüşüyle kararlaştırılmalı (#232).
- App Store Review Guideline 2.5.14, ekran ve kullanıcı etkinliği kaydı için açık rıza ve görünür gösterge ister. Varsayılan açık kayıt bu maddeyle çelişir.
- KVKK/GDPR değerlendirmesi yapılmalı; uygulama ibadet verisi işler ve çocuklara da açıktır.
- Kayıtların saklama süresi ve IP işleme bilgisi gizlilik politikasına yazılmalı.
