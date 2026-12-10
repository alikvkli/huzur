# Plan 012 · Alt gezinme

## Mimari

- **HuzurKit** · `ConfigBundle` içindeki `greetings` geçersiz kılmasını etkin bayraklara uygula. Eski ayarlarda ve yerel varsayılanlarda değer kapalıdır.
- **App** · `RootContentView` sahne seçimini tutar. `MainTabsView` bayraklara göre sistem sekmelerini oluşturur. Vakitler kendi gezinme yığınını ve Kıble ile Favoriler sunumlarını korur. Ayarlar ayrı bir gezinme yığınına sahip sekmedir.
- **Görünüm** · Üst barda sistem araç öğelerini ve paylaşılan `GlassStyle` uzantılarını kullan. Günlük içerik eylemlerinde kaynaklı erişilebilirlik etiketlerini koru.
- **Giriş noktaları** · Paylaşılan widget URL’lerini kökte karşıla. Bildirim dokunuşunda aynı sekmeyi seç. Kilit ekranı ve Dynamic Island için Canlı Etkinlik URL’sini tanımla.

## Doğrulama

HuzurKit paket testleri, iOS Simulator derlemesi ve sekme görünürlüğü ile Zikirmatik için UI testleri.
