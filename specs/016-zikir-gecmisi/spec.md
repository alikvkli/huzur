# Spec 016: Zikir geçmişi

**Issue** [#207](https://github.com/alikvkli/huzur/issues/207)

## Neden

Zikirmatik kullanıcısı, sayaç turlarından ve sıfırlamalarından bağımsız olarak günlük sayımlarını görmek ister.

## Gereksinimler ve kabul kriterleri

- FR-001 — Uygulama ve widget üzerinden her artış, dokunma anındaki yerel güne yazılır. Gece yarısı yeni gün başlar ve kayıt yeniden açıldığında korunur.
- FR-002 — Sayaç sıfırlansa veya zikir silinse de geçmiş satırı ve adı saklanır. Geçmiş yalnızca son 365 yerel günü kapsar.
- FR-003 — Geçmiş ekranı Bugün, Bu hafta ve Toplam özetini, son 7 veya 30 günü, seçili günün zikirlerini ve gün serisini gösterir. Boş geçmiş tek cümleyle açıklanır.
- FR-004 — Geçmiş, onay verilince silinebilir.
- NFR-001 — Geçmiş cihazda saklanır. Ekran Türkçe ve İngilizce, Dynamic Type ve VoiceOver ile kullanılabilir.
