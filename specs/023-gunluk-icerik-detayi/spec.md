# Spec 023: Günün içeriği detayı

Issue: [#260](https://github.com/alikvkli/huzur/issues/260) · Sözleşme: `docs/platform/contract.md` §12 · İlmi inceleme: #39

## Neden
Kartta kısa bir ayet ya da hadis yazar. Kullanıcı ayetin tamamını ya da hadisin ne anlattığını merak ettiğinde uygulamadan çıkmak zorundadır.

## Kullanıcı senaryoları
1. **Ayşe** günün hadisinin altındaki "Açıklamayı oku"ya dokunur; hadisin tam metnini, açıklamasını ve öğrettiklerini okur.
2. **Mehmet** günün ayetinde "Ayeti oku"ya dokunur; kısa metnin alındığı ayetin tamamını ve komşu ayetleri Arapça ve mealiyle okur.
3. **Yönetici** panelde HadeethEnc numarasını yazar, taslak gelir, künyeyi tamamlar ve kaydeder.

## Gereksinimler
- **GD-FR-001** Detayı olan öğede kartın altında bir düğme görünür: ayette "Ayeti oku", diğerlerinde "Açıklamayı oku". Detayı yoksa kart değişmez.
- **GD-FR-002** Düğme detay ekranını sayfa olarak açar. Ayette sıra: ayetin Arapçası ve meali, künye, "Öncesi ve sonrası", "Kaynak". Hadiste: metin, künye ve derece, "Açıklama", "Öğrettikleri", "Rivayetin tamamı", "Kaynak". Uzun metin kısaltılmış açılır. Altta "Kaydet" ve "Paylaş" durur.
- **GD-FR-003** Tam metin karttaki metinle aynıysa yinelenmez. Derece künyenin yanında yazar.
- **GD-FR-004** Arapça metin sağdan sola dizilir ve ekran okuyucuya Arapça olarak bildirilir.
- **GD-FR-005** Kaynak satırı adı ve varsa sürümü yazar. Kaynağa bağlantı açılmaz, ağ isteği yapılmaz.
- **GD-FR-006** Düğme favorilerde de çalışır; favori, eklendiği andaki detayı saklar.
- **GD-FR-007** Paylaşılan metin ve görsel değişmez.
- **GD-FR-010** Panelde "Kaynaktan getir" HadeethEnc numarası ya da `sure:ayet` alır, formu doldurur, kaydetmez. Alanlar yönetici tarafından düzenlenebilir.
- **GD-FR-011** Hadisin künyesi (eser, bölüm, numara) kaynaktan gelmez; yönetici yazar. Boşken kayıt reddedilir.

## İçerik kuralları
- Varsayılan meal `turkish_shahin` (Dr. Ali Özek ve diğerleri).
- Fetva, fıkıh ve akaid içeriği alınmaz; ahlak ve fazilet hadisleri tek tek incelenir. Toplu içe aktarma yoktur.
- Kaynak metni değiştirilmez.

## Kapsam dışı
Bildirim ve widget'ta detay, Türkçe dışında dil, ses, cüz okuma (spec 024).
