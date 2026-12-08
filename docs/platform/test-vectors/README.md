# Ortak test vektörleri

`manifest-v1.json`, sunucu (Java) ile uygulama (Swift) arasında **bayt bayt uyumu** sabitler:

- `configBundle.canonicalUtf8`, RFC 8785 kurallarıyla üretilmiş paket baytlarıdır. `sha256` küçük harf hex değeridir.
- `manifestCanonicalUtf8`, `signature` alanı hariç manifest'in kanonik baytlarıdır. İmza bu baytların üzerine atılır.
- `signatureBase64`, Ed25519 imzasının standart ve dolgulu base64 halidir (§7.1).
- `negative` bölümündeki her girdi doğrulamada **reddedilmelidir**.

Anahtar, RFC 8032 §7.1 TEST 1 anahtarıdır ve herkese açıktır. **Üretimde kullanılmaz.** Üretim açık anahtarı uygulamaya ayrı gömülür. Özel anahtar yalnızca Dokploy ortam değişkenindedir.

Her iki depo da bu dosyanın bir kopyasını testlerinde kullanır. Dosya değişirse iki kopya birlikte güncellenir.
