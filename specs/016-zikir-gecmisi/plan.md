# Plan 016: Zikir geçmişi

## Mimari

- Sayım için uygulama ve widget tek `DhikrStore` girişini çağırır. Geçmiş App Group içinde ayrı bir dosyadır; gün, zikir kimliği, kaydedilen ad ve adet saklanır.
- Gün anahtarı sayım anında yerel saat diliminde belirlenir ve saat dilimi değişince taşınmaz. Hafta başlangıcı sistem takviminden alınır. Toplam yalnızca saklanan günleri kapsar; seri bugün veya dün sona erer.
- Geçmiş ekranı sistem tipografisini ve Swift Charts'ı kullanır. Gün ayrıntısı grafik veya erişilebilir gün düğmeleriyle açılır.

## Doğrulama

- VakitKit birim testleri ve Vakit şeması altında uygulama ile widget simülatör derlemesi.
