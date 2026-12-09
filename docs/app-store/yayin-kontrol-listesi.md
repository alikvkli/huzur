# Yayın öncesi kontrol listesi (#26, #59 RC-T42)

Elle/cihazda yapılacak adımlar; işaretlenmemiştir, yayın sahibi tamamlar.

## Otomatik (CI + yerel)
`scripts/check-dependencies.sh` (CI: `dependency-scan`): paket bağımlılığı yok, yalnızca Apple import'ları, PrayerTimes/Notifications → Remote yok, `URLSession` yalnızca Remote istemcilerinde, Privacy Manifest'ler App Privacy yanıtlarıyla tutarlı.
Ek olarak: `cd Packages/HuzurKit && swift test`, `xcodegen generate && xcodebuild … build`.

## App Store Connect girişi
- [ ] Ad, alt başlık, tanıtım, anahtar kelimeler, açıklama, sürüm notu: `docs/app-store/metadata-tr.md`
- [ ] App Privacy: veri toplanıyor → Usage Data / Product Interaction, Data Not Linked to You, izleme yok, amaç Analytics (`docs/privacy/app-privacy-etiketi.md`); başka tür işaretlenmez
- [ ] Privacy Policy / Support / Marketing URL'leri canlı ve 200 dönüyor
- [ ] Ekran görüntüleri (6.9" ve 6.5") `docs/app-store/screenshots/` — şu an yalnızca 6.9 klasörü var; 6.5" eksik, çekilmeli
- [ ] Uygulama ikonu: `docs/app-store/icon/AppIcon.svg` kaynak; Assets'teki 1024 px ikon güncel
- [ ] Yaş sınırı 4+, kategori Lifestyle/Reference, telif adı

## Uçtan uca manuel tur (RC-T42, staging yayınına karşı)
- [ ] İmzalı manifest: geçerli imzalı paket uygulanır; imzası bozuk paket reddedilir, yerleşik içerik sürer
- [ ] Çevrimdışı: uçak modunda ilk açılış ve sonraki açılışlar; vakitler ve bildirimler etkilenmez
- [ ] Düşük Veri modu: ağır paketler indirilmez, yalnızca manifest denetimi
- [ ] Anonim istatistik kapalıyken (varsayılan) ağ trafiğinde `/metrics` isteği yok; açınca günde en fazla 1 istek
- [ ] Konum izni verilmeden şehir seçerek kullanım; konum hiçbir isteğe girmiyor (proxy ile doğrula)
- [ ] Bildirim, widget ve Live Activity gerçek cihazda
