# Plan 013: Zikirmatik v2

## Mimari

- `DhikrCounterView` mevcut `AppModel` vakit bilgisinden atmosferi alır ve sistem araç çubuğu ile sekme gezinmesine katılır.
- Sayaç, ilerleme ve eylemler aynı görünümde sunulur. Dikey alan yetmediğinde içerik kaydırılır.
- `DhikrListView` ve `DhikrEditView` gruplu listeler ile sistem gezinme öğelerini kullanır.
- Sayım, tur, titreşim tercihi ve widget yenileme mevcut `AppModel` ve `HuzurKit` akışlarını kullanır.

## Doğrulama

- HuzurKit testlerini ve iOS Simulator derlemesini çalıştır.
- Simülatörde sayaç yerleşimini, bir dokunuşu ve liste girişini kontrol et.
