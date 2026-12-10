# Görevler: 011 — Tebrikler (#133)

`[T]` = önce test yazılır (Anayasa V). `[P]` = paralel çalışabilir (ayrık dosya kümeleri).

## Faz 0 — Sözleşme ve taslak
- [x] TB-T01 Taslak onayı (`docs/design/roadmap2-mockup.html`)
- [x] TB-T02 Sözleşme §9: `greetings` paketi, dosyalar, admin uçları (#134)

## Faz A — API (huzur-admin-api#46) [P]
- [ ] TB-T10 [T] Kategori ve tebrik tabloları, tohum kategoriler, CRUD ve sıralama uçları — TB-FR-011
- [ ] TB-T11 [T] Yükleme: tür/boyut sınırı, üstveri silme, iki boy JPEG, baskın renk, public bucket — TB-NFR-001
- [ ] TB-T13 [T] Video: ffmpeg dönüştürme, poster, süre sınırı, konum/üstveri silme, işlem durumu — TB-FR-070, TB-NFR-001
- [ ] TB-T12 [T] Yayında `greetings` kind'ı, `greetings`/`greetingSuggestions` bayrakları, silinen dosya temizliği — TB-FR-040, 044, 061

## Faz B — HuzurKit (#135)
- [ ] TB-T20 [T] `GreetingsBundle`, `BundleKind.greetings`, isteğe bağlı paket, bayraklar — TB-FR-040, 043, 044, AC-6
- [ ] TB-T21 [T] Filtre, sıralama, sayfalayıcı — TB-FR-005, 041, AC-2
- [ ] TB-T22 [T] Dosya indirme, sha256 doğrulama, LRU önbellek — TB-FR-040, 042, AC-3

## Faz C — Uygulama (Faz B'den sonra)
- [ ] TB-T30 Akış ekranı, kategori kapsülü, yer tutucu, önden indirme, yakınlaştırma, yenileme, durum ekranları (#136) — TB-FR-001…007, 010…012, 050…052, AC-1, AC-7
- [ ] TB-T34 Video oynatma: sessiz otomatik oynatma, döngü, ses aç/kapa, önden yükleme, Düşük Veri Modu (#136) — TB-FR-070…073, AC-9, AC-10
- [ ] TB-T31 Paylaş ve İndir, izin akışı (#137) — TB-FR-020…023, AC-5
- [ ] TB-T32 [T] Favori deposu, düğme ve Favoriler filtresi (#138) — TB-FR-030, 031, AC-4
- [ ] TB-T33 [T] Ana sayfa öneri satırı ve kategoriyle açma (#139) — TB-FR-060, 061, AC-8

## Faz D — Panel (huzur-admin-web#53, Faz A'dan sonra) [P]
- [ ] TB-T40 Tebrikler sayfası: çoklu görsel/video yükleme, ızgara, işlem durumu, alan düzenleme, sıralama, onay anahtarı, kategori çekmecesi, önizleme

## Faz E — Doğrulama
- [ ] TB-T50 `swift test` + `xcodebuild` (App + Widgets)
- [ ] TB-T51 Erişilebilirlik: VoiceOver, AX5, koyu mod, Hareketi/Saydamlığı Azalt; 2000 öğe denemesi — TB-NFR-002, 003
- [ ] TB-T52 Gizlilik taraması ve metin denetimi — TB-NFR-001, 004
