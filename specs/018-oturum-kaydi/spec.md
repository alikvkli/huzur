# Spec 018: Oturum kaydı (Session Replay)

**Issue** [#223](https://github.com/alikvkli/huzur/issues/223)

## Neden

Kullanıcıların uygulamada nerede takıldığını görmek ve hataları yeniden üretmek için ekran kaydı gerekir. Anonim sayaçlar bunu göstermez.

**Karar (proje sahibi, 2026-12-24):** Kayıt yayın sürümünde bulunur, varsayılan açıktır ve kullanıcı Ayarlar'dan kapatabilir. Anayasa Madde I buna göre değişmiştir.

## Gereksinimler ve kabul kriterleri

- FR-001 — Kayıt varsayılan açıktır. Kullanıcı ayrı seçim yapmadıysa "Anonim kullanım istatistiği" ayarını izler; istatistiği kapatmış kişi kaydedilmez.
- FR-002 — Ayarlar → Gizlilik → Ekran kaydı ekranı neyin gönderildiğini açıklar ve kaydı kapatır. Kapatınca kayıt hemen durur, gönderilmemiş veri silinir ve seçim yeni açılışta korunur.
- FR-003 — Şehir adı, kıble derecesi, namaz işaretleri, kaza sayıları ve zikir verileri görüntü cihazdan çıkmadan örtülür. Metin girişleri SDK tarafından örtülür. SDK, SwiftUI metinlerini okuyamadığı için her öğe `replayMasked()` ile işaretlenir. Oruç takibi ekranı görünürken kayıt tamamen durur (`replaySuspended()`, spec 019 KO-NFR-002).
- FR-004 — Menü, başlık, düğme ve açıklama yazıları okunur kalır. `maskAllText` ve `wireframeOnly` kullanılmaz.
- FR-005 — Kullanıcı kimliği, konum veya şehir gönderilmez; `identify` çağrılmaz (hesap yok).
- FR-006 — Düşük Veri ve Düşük Güç modunda kayıt yapılmaz. Testlerde kayıt başlamaz.
- FR-007 — Gizlilik politikası, App Store metni, gizlilik etiketi ve Hakkında ekranı kaydı doğru anlatır.
- NFR-001 — SDK yalnızca uygulama hedefine bağlanır ve yalnızca `SessionRecording.swift` tarafından import edilir.

## Bilinen sınırlar

- Vakit saatleri, kıble kadranı ve saat dilimi görünür; bunlardan bölge yaklaşık olarak çıkarılabilir.
- Dokunma konumları kaydedilir. Örtülü bir namaz işaretine dokunulduğu konumdan anlaşılabilir.

## Yayından önce

- App Store Review Guideline 2.5.14, ekran ve kullanıcı etkinliği kaydı için açık rıza ve görünür gösterge ister. Varsayılan açık kayıt bu maddeyle çelişir.
- KVKK/GDPR değerlendirmesi yapılmalı; uygulama ibadet verisi işler ve çocuklara da açıktır.
- Kayıtların saklama süresi ve IP işleme bilgisi gizlilik politikasına yazılmalı.
