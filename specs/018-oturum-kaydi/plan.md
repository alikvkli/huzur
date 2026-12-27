# Plan 018

- SDK `0.10.0`, `Vendor/SessionReplay-0.10.0` altında yerel paket. Arşiv SHA-256: `82a88f539cebc002f5cf14ed74b0755cf8d8b03656a3232a645eae63ed72880c`. Kaynağı değiştirilmez.
- `SessionRecording` tek giriş noktasıdır: ayar, pencere, başlatma ve durdurma. `SessionRecordingAnchor` SwiftUI kökünden `UIWindow`'u verir.
- `replayMasked()`, öğenin üstüne saydam ve dokunmayı geçiren bir `UIView` koyar ve onu `SessionReplay.block` ile işaretler. Resme çevrilen görünümlerde (`ImageRenderer`) kullanılmaz.
- `replayScreen(_:)`, SwiftUI ekranlarına sabit ad verir.
- Bağımlılık denetimleri (`DependencyAuditTests`, `scripts/check-dependencies.sh`) yalnızca bu paketi ve bu tek import'u tanır.
