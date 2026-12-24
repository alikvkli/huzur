# Plan 018

- SDK `0.6.0`, `Vendor/SessionReplay-0.6.0` altında yerel paket. Arşiv SHA-256: `a18cea589b30f6192fcc8b85e25dbcf3de582b86d1e7ac08d3264d25a5470b44`. Kaynağı değiştirilmez.
- `SessionRecording` tek giriş noktasıdır: ayar, pencere, başlatma ve durdurma. `SessionRecordingAnchor` SwiftUI kökünden `UIWindow`'u verir.
- `replayMasked()`, öğenin üstüne saydam ve dokunmayı geçiren bir `UIView` koyar ve onu `SessionReplay.block` ile işaretler. Resme çevrilen görünümlerde (`ImageRenderer`) kullanılmaz.
- `replayScreen(_:)`, SwiftUI ekranlarına sabit ad verir.
- Bağımlılık denetimleri (`DependencyAuditTests`, `scripts/check-dependencies.sh`) yalnızca bu paketi ve bu tek import'u tanır.
