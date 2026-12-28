# Spec 024: Hatimde cüz okuma (taslak)

Issue: [#261](https://github.com/alikvkli/huzur/issues/261) · Önkoşul: spec 020, 022 · İlmi inceleme: #39

**Durum: taslak.** Aşağıdaki iki koşul sağlanmadan kodlanmaz.
1. QuranEnc `turkish_shahin` mealinin uygulamada yeniden yayınlanabildiği yazılı doğrulanır.
2. Arapça metin ve yazı tipi ilmi incelemeden geçer.

## Neden
Hatim yalnızca cüz işaretler; okumak için başka bir uygulama ya da mushaf gerekir.

## Gereksinimler
- **CO-FR-001** Kişisel hatimde ve grupta kullanıcının cüzünde "Oku" düğmesi cüzü açar.
- **CO-FR-002** Ekran sure başlıkları, ayet numarası, Arapça metin ve isteğe bağlı meal gösterir. Meal ve yazı boyutu tercihi cihazda saklanır.
- **CO-FR-003** Son okunan ayet cihazda saklanır; cüz yeniden açılınca oradan sürer. Okumak cüzü kendiliğinden işaretlemez; sonda "Okudum" önerilir.
- **CO-FR-004** Cüz bir kez indirilir, sonra çevrimdışı açılır.
- **CO-FR-005** Kaynak ve meal sürümü ekranda yazar.
- **CO-FR-006** Oturum kaydı bu ekranda durur (spec 019).

## Dağıtım (sözleşmeye eklenecek)
Yeni `quran` kind'ı 30 cüz dosyasının adını, boyutunu ve SHA-256 özetini taşır; dosyalar `greetings` gibi ayrı indirilir. İstemci özeti tutmayan dosyayı kullanmaz. İstek yalnızca dosya adını içerir; hangi hatme ait olduğu gönderilmez.

## Kapsam dışı
Ses, tefsir, arama, sayfa düzeninde mushaf.
