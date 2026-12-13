# Uygulama planı

- `VakitKit/Theme/Sky.swift`: evre eşlemesi, tohumlu yıldız üretimi, evre+görünüm başına renk ve opaklık (`SkyStyle`). Saf mantık, birim testli.
- `VakitKit/Theme/SkyCloudTexture.swift`: Hava Durumu benzeri kabarık bulutlar için yatayda dikişsiz fraktal gürültü dokusu (üstü aydınlık, altı gölgeli). Uygulama dokuyu arka planda bir kez üretip önbelleğe alır, iki katmanı farklı hızda kaydırır.
- Kontrast: bulut bandı üstte (`y ≤ 0,55`), ufuk ışıması altta (`y ≥ 0,6`). Test her palette, her yükseklikte katmanların en yoğun hâlini zeminle harmanlayıp oranı denetler. Bulut katmanları tek grupta çizildiği için üst üste binme opaklık sınırını aşmaz.
- `App/Sources/Views/Home/SkyLayer.swift`: `Canvas` + `TimelineView(.animation(minimumInterval:paused:)` (yıldız 12, bulut 10 fps); görsel dosya yok.
- Duraklatma: Hareketi Azalt, Düşük Güç, `scenePhase`, seçili sekme, gezinme ve açık sayfalar.
- DEBUG: `-skyPhase night|dawn|day|afternoon|dusk` evreyi (ve paleti) zorlar.
