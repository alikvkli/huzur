# Ayet havuzu genişletme raporu (#20)

`scripts/fetch-ayet.py` üretir; elle düzenlenmez. İçe aktarma dosyası: `docs/content/ayet-genisletme.json`.

## Sayılar

| | Adet |
|---|---|
| Canlı content paketi v7 içindeki ayet | 68 |
| Yeni ayet (iki kaynakta aynı) | **401** |
| Toplam (içe aktarma sonrası) | **469** |
| Kaynak uyuşmazlığı nedeniyle alınmayan | 3 |
| Diğer nedenlerle elenen | 133 |

## Kaynaklar

- Metin: [Tanzil `tr.yazir`](https://api.alquran.cloud/v1/quran/tr.yazir) (Elmalılı, sadeleştirilmiş).
- Kontrol: [kuranmeali.com, «Elmalılı (sadeleştirilmiş)»](https://www.kuranmeali.com/AyetKarsilastirma.php?sure=1&ayet=1).
- quran.com meali no. 52 de aynı metin (6236 ayetin tamamı Tanzil ile aynı).
- `source` alanı: «Elmalılı Hamdi Yazır, Hak Dini Kur’an Dili (sadeleştirilmiş)».
- Karşılaştırmada noktalama, kesme işareti, inceltme (^), büyük/küçük harf ve boşluk yok sayılır; harf farkı eler.

## Yayından önce bilinmesi gerekenler

1. **Canlıdaki üslupla aynı değil.** Canlıdaki 68 ayet yayımlanmış bir sadeleştirmeden alınmamış; kaynak
   etiketleri «Huzur tarafından günümüz Türkçesine uyarlanmıştır» ya da «Kur'ân-ı Kerîm». Tanzil metniyle birebir aynı
   olan yalnız **1/68**, ortalama kelime örtüşmesi **%59**. Bu dosya en yakın yayımlanmış sadeleştirmeyi
   kullanır; uygulamada iki metin yine biraz farklı okunacak (örn. «ilâh», «Onun için», parantezli açıklamalar).
2. **İki kaynak bağımsız dizgi değil.** Metinleri aynı; ortak dizgi hatalarını bu kontrol yakalamaz. Dosyada görülen
   bozuk ya da bağlama muhtaç metinler elle elendi (`scripts/ayet-elenenler.txt`).
3. **İlmi kontrol yapılmadı.** Dosyada tümü `reviewed: false`. Ayet seçimi (bağlamsız okunabilirlik) editöryel bir tercihtir.

## Panele aktarma

```bash
export HUZUR_ADMIN_API=...        # yönetim API'sinin kök adresi
export HUZUR_ADMIN_USER=...
export HUZUR_ADMIN_PASSWORD=...
python3 scripts/import-ayet.py            # deneme: yalnız listeler, yazmaz
python3 scripts/import-ayet.py --apply    # kaydeder
```

Panelde zaten bulunan ayetler (sure:ayet) atlanır; betik yeniden çalıştırılabilir.

**Dikkat:** API'ye kaydetmek öğeyi doğrudan onaylı sayar ve otomatik yayını sıraya alır
(`ContentItemService.create` → `Approvals.saved`). Taslak olarak bekletme yok: içerik kontrolü `--apply`
**öncesinde** bitmeli.

## Uyuşmayanlar (Tanzil ≠ kuranmeali.com)

- Yûsuf 12:101: 101. ayet: «{*}» ≠ «»; «topluca Mısır’a gelip Yusuf’un yanına vardılar. Rivayet olunur ki, Yusuf ve Melik, yanlarında dört bin asker, birtakım devlet adamları ve Mısır halkından çok sayıda insan, gelen kafileyi karşılamaya çıkmışlardı. Yakub Aleyhisselam, oğlu Yahuda’ya dayanarak yürüyordu, karşıdan gelen kafileye ve atlılara bakıp, "Ey Yahuda, şu karşıdaki adam Mısır’ın Firavun’u mu?" diye sordu. O da "Hayır, Firavun değil, oğlun" dedi. Yaklaştıkları zaman Yusuf’dan önce Yakup selam verdi ve "Selam sana ey hüzünleri gideren" dedi{*}ilh.» ≠ «... Devamı..»
- Ra'd 13:26: 26. ayet: «düna» ≠ «dünya»
- Zâriyât 51:15-16: 15. ayet: «» ≠ «15,16.»

## Diğer elenenler

- Fâtiha 1:2-3: cümle tamamlanmıyor (virgülle bitiyor)
- Bakara 2:44: belli bir topluluğa hitap (bağlam gerekir)
- Bakara 2:112: «hayır:» ile bir iddiaya cevap veriyor
- Bakara 2:128: duanın devamı («bizim ikimizi»)
- Bakara 2:156: öncesine bağlı yarım cümle («ki ...»)
- Bakara 2:157: «işte onlar» öncesine bağlı
- Bakara 2:164: uzun (427 karakter > 400)
- Bakara 2:177: uzun (550 karakter > 400)
- Bakara 2:185: uzun (447 karakter > 400)
- Bakara 2:216: savaş hükmü
- Bakara 2:255: uzun (521 karakter > 400)
- Bakara 2:264: uzun (434 karakter > 400)
- Bakara 2:276: faiz hükmü ve inkârcılara dair
- Âl-i İmrân 3:14: dünyevî arzular sıralaması; kartta yanlış anlaşılabilir
- Âl-i İmrân 3:16: öncesine bağlı («Onlar ki ... derler»)
- Âl-i İmrân 3:17: öncesine bağlı sıralama (yarım cümle)
- Âl-i İmrân 3:26: tırnak ya da parantez eşleşmiyor
- Âl-i İmrân 3:101: belli bir duruma hitap
- Âl-i İmrân 3:103: uzun (409 karakter > 400)
- Âl-i İmrân 3:108: «İşte bunlar» öncesine bağlı
- Âl-i İmrân 3:136: «İşte onların» öncesine bağlı
- Âl-i İmrân 3:138: «Bu» öncesine bağlı
- Âl-i İmrân 3:146: savaş bağlamı
- Âl-i İmrân 3:147: savaş bağlamı
- Âl-i İmrân 3:148: «kendilerine» öncesine bağlı
- Âl-i İmrân 3:174: savaş sonrası anlatım
- Âl-i İmrân 3:192: duanın devamı, tek başına eksik
- Âl-i İmrân 3:195: uzun (412 karakter > 400)
- Âl-i İmrân 3:198: «Lâkin» ile öncesine bağlı
- Âl-i İmrân 3:200: cihad/nöbet bağlamı
- Nisâ 4:36: kölelikten söz ediyor; kartta yanlış anlaşılabilir
- Nisâ 4:79: bağlam gerektirir
- Nisâ 4:114: «onların» öncesine bağlı
- Nisâ 4:146: istisna cümlesi («Ancak ... müstesna»)
- Mâide 5:16: «o kitabla» öncesine bağlı
- En'âm 6:54: tırnak ya da parantez eşleşmiyor
- En'âm 6:127: «Onlar için» öncesine bağlı
- En'âm 6:163: 6:162'nin devamı
- A'râf 7:23: kıssa diyaloğu («Dediler ki»)
- A'râf 7:42: cümle bozuk («bulunanlarki»)
- A'râf 7:43: «Orada» öncesine bağlı
- A'râf 7:96: geçmiş toplulukların kıssası
- A'râf 7:128: Musa kıssası (bağlam)
- A'râf 7:156: Musa kıssası (bağlam)
- A'râf 7:206: «Zira» ile öncesine bağlı
- Enfâl 8:4: «işte hakka mü’minler onlar» öncesine bağlı
- Enfâl 8:33: Mekke müşriklerine dair (bağlam)
- Enfâl 8:46: savaş bağlamı
- Enfâl 8:53: «Bu, şundan» öncesine bağlı
- Tevbe 9:105: tırnak ya da parantez eşleşmiyor
- Tevbe 9:112: «(Bunlar)» ile öncesine bağlı sıralama
- Yûnus 10:63: 10:62'nin devamı
- Yûnus 10:64: 10:62-63'ün devamı
- Yûnus 10:85: kıssa anlatımı
- Yûnus 10:86: kıssa anlatımı, yarım cümle
- Hûd 11:61: Salih kıssası
- Hûd 11:88: uzun (433 karakter > 400)
- Yûsuf 12:53: Yusuf kıssasında bir kişinin sözü
- Yûsuf 12:64: kıssa diyaloğu
- Yûsuf 12:86: kıssa diyaloğu («Dedi ki»)
- Yûsuf 12:87: kıssa diyaloğu
- Yûsuf 12:90: kıssa diyaloğu
- Ra'd 13:22: öncesine bağlı sıralama
- Ra'd 13:24: meleklerin cennet ehline sözü (bağlam)
- İbrâhîm 14:40: tırnak ya da parantez eşleşmiyor
- Nahl 16:128: «zira» ile öncesine bağlı
- İsrâ 17:7: İsrailoğulları’na dair
- İsrâ 17:27: «Çünkü» ile öncesine bağlı
- İsrâ 17:30: «Çünkü» ile öncesine bağlı
- İsrâ 17:109: öncesine bağlı («Ve ağlıyarak ...»)
- Kehf 18:39: kıssa diyaloğu
- Kehf 18:109: yazım bozukluğu («Deki»)
- Tâhâ 20:7: yazım bozukluğu («bilki», çift noktalama)
- Tâhâ 20:25-28: tırnak ya da parantez eşleşmiyor
- Enbiyâ 21:88: 21:87'nin devamı
- Hac 22:34-35: kurban hükmü
- Hac 22:37: kurban hükmü
- Mü'minûn 23:1-2: cümle tamamlanmıyor
- Mü'minûn 23:3: öncesine bağlı sıralama
- Mü'minûn 23:8: öncesine bağlı sıralama
- Mü'minûn 23:12-14: uzun (467 karakter > 400)
- Mü'minûn 23:109: öncesine bağlı yarım cümle
- Nûr 24:31: uzun (796 karakter > 400)
- Nûr 24:35: uzun (505 karakter > 400)
- Nûr 24:38: «Çünki» ile öncesine bağlı
- Furkân 25:64: öncesine bağlı sıralama
- Furkân 25:65: öncesine bağlı sıralama
- Furkân 25:67: öncesine bağlı sıralama
- Furkân 25:70: istisna cümlesi («Ancak ...»)
- Furkân 25:72: öncesine bağlı sıralama
- Neml 27:19: Süleyman kıssası, «O da bunun sözünden» öncesine bağlı
- Neml 27:40: Süleyman kıssası
- Neml 27:62: «Yoksa» ile öncesine bağlı
- Kasas 28:16: Musa kıssası (bağlam)
- Kasas 28:24: Musa kıssası (bağlam)
- Rûm 30:40: putperestlerle tartışma bağlamı
- Lokmân 31:18: tırnak ya da parantez eşleşmiyor
- Lokmân 31:19: «eşekler sesi» ifadesi
- Secde 32:16: «Onların» öncesine bağlı
- Secde 32:17: «Şimdi» ile öncesine bağlı
- Ahzâb 33:35: uzun (526 karakter > 400)
- Ahzâb 33:48: kâfir ve münafıklar bağlamı
- Ahzâb 33:71: «Ki ...» ile öncesine bağlı
- Sebe' 34:1: cümle tamamlanmıyor («:» ile bitiyor)
- Sebe' 34:46: Peygamber’e yöneltilen ithama cevap
- Fâtır 35:6: «Çünkü» ile öncesine bağlı
- Fâtır 35:30: «Çünkü» ile öncesine bağlı
- Fâtır 35:34: cennet ehlinin sözü; tırnak kapanmıyor
- Yâsîn 36:58: «(Onlara)» ile öncesine bağlı
- Sâd 38:35: Süleyman kıssası
- Zümer 39:9: «Yoksa» ile öncesine bağlı
- Zümer 39:18: «O kullarımı ki» öncesine bağlı
- Zümer 39:23: boş parantez
- Zümer 39:36: cümle tamamlanmıyor (virgülle bitiyor)
- Zümer 39:54: «Onun için» ile öncesine bağlı
- Mü'min 40:44: kıssa diyaloğu
- Fussilet 41:35: «O rütbeye» öncesine bağlı
- Şûrâ 42:23: «bununla» öncesine bağlı
- Zuhruf 43:13-14: «Ki sırtlarına ...» yarım cümle
- Ahkâf 46:15: uzun (493 karakter > 400)
- Muhammed 47:7: savaş bağlamı
- Hucurât 49:6: yazım bozukluğu («getirirsen»)
- Hucurât 49:11: yazım bozukluğu («İmandan sora»)
- Kâf 50:39-40: yazım bozukluğu («namazalarını»)
- Zâriyât 51:17-18: öncesine bağlı
- Zâriyât 51:19: öncesine bağlı
- Haşr 59:10: «Onlardan sonra» öncesine bağlı
- Mümtehine 60:4: uzun (521 karakter > 400)
- Nûh 71:10-12: Nuh kıssası («Gelin dedim»)
- İnsân 76:25-26: yazım bozukluğu («Sabahakşam»)
- Tîn 95:4: yeminin cevabı («Ki ...»)
- İhlâs 112:1-4: tırnak ya da parantez eşleşmiyor
- Felak 113:1-5: tırnak ya da parantez eşleşmiyor
