# Dini günler tarih araştırması (2026-12 – 2028-12)

Araştırma tarihi: 2026-12-10 · Veri: [`dini-gunler.json`](dini-gunler.json) · 22 kayıt, hepsi `verified: true` · Refs #167

## Kaynaklar

| Yıl | Birincil (Diyanet, Vakit Hesaplama) | İkinci kaynak |
|---|---|---|
| 2026 (Aralık) | [dinigunler.php?yil=2026](https://vakithesaplama.diyanet.gov.tr/dinigunler.php?yil=2026) | [Milli Gazete](https://www.milligazete.com.tr/diyanet-takvimi-2027-recep-saban-ve-ramazan-uc-aylarin-baslangici-ile-ilk-kandil-ayni-gune-denk-geliyor) |
| 2027 | [2027 Dini Günler Listesi](https://vakithesaplama.diyanet.gov.tr/icerik.php?icerik=154) | [takvimler.com.tr](https://takvimler.com.tr/dini-gunler/2027) |
| 2028 | [2028 Yılı Dini Günler](https://vakithesaplama.diyanet.gov.tr/icerik.php?icerik=185) | [İyilik Öncüleri](https://iyilikonculeri.org/2028-yili-dini-gunler-ve-bayramlar-takvimi) |

- JSON, üç Diyanet tablosundan ayrıştırılan satırlarla betikle karşılaştırıldı: 22/22, eksik ya da fazla kayıt yok. İkinci kaynaklar sayfa metninden okunarak karşılaştırıldı.
- `dinigunler.php?yil=2027` ve `yil=2028` adresleri boş sayfa döndürüyor. Bu yılların listesi `icerik.php` adreslerinde.
- İkinci kaynaklar ayrı yayıncılardır, ama tarihlerini Diyanet takviminden alırlar. Yaptıkları kontrol aktarım hatasını yakalar, bağımsız bir hilal hesabı değildir.

## Uyuşmazlıklar

Diyanet ile ikinci kaynaklar arasında tarih farkı bulunmadı.

## Yorum kararları

- **Kandil tarihi:** 2028 listesi kandilleri `11/12 OCAK` biçiminde iki günle veriyor. Akşamı kandil gecesi olan ilk gün alındı (Berat 11.01, Mevlid 02.08, Regaip 23.11, Miraç 13.12, Berat 30.12). Bazı sitelerde görülen ikinci gün (örneğin Regaip için 24 Kasım) bu yüzden kullanılmadı.
- **Kapsam:** Görevde "1448 ve 1449" ile "2026 Aralık – 2028 Aralık" birlikte geçiyor. Aralık 2028'e kadarki Hicri 1450 günleri de eklendi (`date` ≥ `2028-05-25` olan 7 kayıt). Yalnız 1448–1449 isteniyorsa bunlar silinebilir.
- **Arife türü:** Kurban Bayramı Arifesi `type: "bayram"`, `greetingCategory: "bayram"`.
- **Aynı gün:** 10.12.2026'da hem Üç Ayların Başlangıcı hem Regaip Kandili var; iki ayrı kayıt olarak girildi.

## Depoda dikkat edilmesi gerekenler (bu PR'da değiştirilmedi)

- `docs/platform/contract.md` §10.1 örneği Kurban Bayramı'nı 17–20 Mayıs 2027 gösteriyor. Diyanet: **16–19 Mayıs 2027**.
- `docs/design/dini-gunler-mockup.html` Kurban Bayramı Arifesi'ni 16 Mayıs, Ramazan Bayramı Arifesi'ni 9 Mart 2027 gösteriyor. Diyanet: **15 Mayıs** ve **8 Mart 2027**.
