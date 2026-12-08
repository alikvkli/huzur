# Spec 007: Kerahat vakti — hesaplama katmanı

Issue: #35 (R-006) · İlgili: #39 (UX-002, ilmi inceleme)

## Neden
Nafile namaz kılınması mekruh olan üç aralık (güneş doğduktan sonra, istiva, güneş batmadan önce) kullanıcıya gösterilmek ve isteğe bağlı uyarı olarak verilmek isteniyor. Bu aralıklar mevcut cihazdaki vakit motorundan türetilir; yeni bir veri kaynağı ya da ağ erişimi eklenmez (Anayasa I, II).

## Kapsam (bu tur)
- **Yalnızca `HuzurKit` API'si.** Arayüz, bildirim ve ayar ekranı bu turda **yoktur**.
- **Süreler dini hükümdür.** Varsayılan süreler #39 ilmi incelemesinden geçmeden kullanıcıya hiçbir yüzeyde (ekran, widget, bildirim) gösterilmez (Anayasa III). UI/bildirim işi #39 onayından sonra ayrı bir işte eklenir.

## Terimler
- **Doğuş kerahati** = Güneş vaktinden başlayarak `afterSunriseMinutes` dakika.
- **İstiva kerahati** = Öğle vaktinden `beforeNoonMinutes` dakika önce başlar, Öğle vaktinde biter.
- **Gurub kerahati** = Akşam vaktinden `beforeSunsetMinutes` dakika önce başlar, Akşam vaktinde biter.
- Aralıklar yarı açıktır: `[başlangıç, bitiş)`.

## Gereksinimler
- **KR-FR-001** Girdi o günün mevcut vakit modeli `DayPrayerTimes`'tır; yeni vakit tipi tanımlanmaz. Çıktı, türü ve başlangıç/bitişi olan kerahat aralıklarıdır (kronolojik sırada).
- **KR-FR-002** Süreler tek bir `KerahatConfiguration` tipinde toplanır. Varsayılanlar: doğuştan sonra 45 dk, istivadan önce 10 dk (Öğle'ye kadar), Akşam'dan önce 45 dk. Her varsayılan #39 incelemesi bekler. Süresi 0 olan aralık üretilmez.
- **KR-FR-003** "Şu an kerahat mi / sıradaki aralık ne" sorgusu: bir an için içinde bulunulan aralığı ya da sıradaki aralığı verir. Sorgu gece yarısını aşar (akşamdan sonra sıradaki aralık ertesi günün doğuş kerahatidir).
- **KR-FR-004** Aralıklar çakışmaz: çakışma olursa sonraki aralığın başlangıcı öncekinin bitişine çekilir, boş kalan aralık atılır. Böylece toplam kerahat kapsamı korunur; çakışan kısım önceki türün etiketini taşır.
- **KR-FR-005** Kutup bölgesi / tutarsız vakit: Güneş < Öğle < Akşam sırası bozuksa o gün için aralık üretilmez (emin olmadığımız bir hükmü göstermeyiz).
- **KR-NFR-001** Hesap saf ve deterministiktir; saat, ağ ya da konum erişimi yoktur.

## Kabul kriterleri
- **AC-1** İstanbul'da bir gün için üç aralık varsayılan sürelerle Güneş/Öğle/Akşam'a göre doğru üretilir (KR-FR-001, KR-FR-002).
- **AC-2** Sınır anları: aralığın başlangıcı içeride, bitişi dışarıdadır (KR-FR-003).
- **AC-3** Akşamdan sonra ve gece yarısından sonra sıradaki aralık ertesi/aynı günün doğuş kerahatidir (KR-FR-003).
- **AC-4** Süresi 0 olan tür üretilmez; çakışan aralıklar kırpılır ve birleşim korunur (KR-FR-002, KR-FR-004).
- **AC-5** Sırası bozuk vakitlerde boş liste; yüksek enlemde (Tromsø, yaz/kış) çıktı sıralı, çakışmasız ve geçerlidir (KR-FR-005).
- **AC-6** `swift test` yeşil, `xcodebuild` BUILD SUCCEEDED.
