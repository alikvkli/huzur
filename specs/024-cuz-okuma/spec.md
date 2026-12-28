# Spec 024: Hatimde cüz okuma (taslak)

Issue: [#261](https://github.com/alikvkli/huzur/issues/261) · Önkoşul: spec 020, 022 · İlmi inceleme: #39

**Durum: taslak.** Aşağıdaki iki koşul sağlanmadan kodlanmaz.
1. QuranEnc `turkish_shahin` mealinin uygulamada yeniden yayınlanabildiği yazılı doğrulanır.
2. Arapça metin, yazı tipi ve cüz sınırları ilmi incelemeden geçer. QuranEnc metni Medine mushafı imlasındadır; Türkiye'de yaygın mushafın imlası ve bazı cüz başlangıçları farklı olabilir.

## Neden
Hatim yalnızca cüz işaretler; okumak için başka bir uygulama ya da mushaf gerekir.

## Gereksinimler
- **CO-FR-001** Kişisel hatimde ve grupta kullanıcının cüzünde "Oku" düğmesi cüzü açar.
- **CO-FR-002** Ekran sure başlıkları, ayet numarası, Arapça metin ve isteğe bağlı meal gösterir. Meal ve yazı boyutu tercihi cihazda saklanır.
- **CO-FR-003** Son okunan ayet cihazda saklanır; cüz yeniden açılınca oradan sürer. Okumak cüzü kendiliğinden işaretlemez; sonda "Okudum" önerilir.
- **CO-FR-004** Metin ilk "Oku"da bir kez indirilir, sonra bütün cüzler çevrimdışı açılır.
- **CO-FR-005** Kaynak ve meal sürümü ekranda yazar.
- **CO-FR-006** Oturum kaydı bu ekranda durur (spec 019).

## Dağıtım (sözleşmeye eklenecek)
Yeni `quran` kind'ı tek bir Kur'an dosyasının SHA-256 özetini, boyutunu ve kaynağını taşır; dosya ayrı indirilir. İstemci özeti tutmayan dosyayı kullanmaz.

Tek dosya seçildi, çünkü 6.236 ayetin Arapçası ve meali 2,3 MB, sıkıştırılmış 0,7 MB'tır (ölçüm: QuranEnc `turkish_shahin` 1.0.1). Ayrıca 30 ayrı dosyada istek adı okunan cüzü sunucuya gösterirdi; tek dosyada göstermez.

## Kapsam dışı
Ses, tefsir, arama, sayfa düzeninde mushaf.
