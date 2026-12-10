# Ayet havuzu genişletme raporu (#20)

`scripts/fetch-ayet.py` üretir; elle düzenlenmez. İçe aktarma dosyası: `docs/content/ayet-genisletme.json`.

## Sayılar

| | Adet |
|---|---|
| Canlı content paketi v7 içindeki ayet | 68 |
| Yeni ayet (iki kaynakta aynı) | **344** |
| Toplam (içe aktarma sonrası) | **412** |
| Kaynak uyuşmazlığı nedeniyle alınmayan | 85 |
| Diğer nedenlerle elenen | 108 |

## Kaynaklar

- Metin: [Vikikaynak, «Kur'an/… Suresi»](https://tr.wikisource.org/wiki/Kur%27an) (Muhammed Hamdi Yazır meali; sayfa sürümleri en altta).
- Kontrol: [kuranmeali.com, «Elmalılı Meali (Orijinal)»](https://www.kuranmeali.com/AyetKarsilastirma.php?sure=1&ayet=1).
- Kullanılmadı: quran.com (52), tanzil / alquran.cloud `tr.yazir`. Bunlar orijinal değil, sadeleştirilmiş metin veriyor.
  Tanzil metni yalnızca bir kez, kesik ayet aramak için uzunluk karşılaştırmasında kullanıldı.
- Arapça metin yok: içerik şemasında böyle bir alan yok. Kısa alıntı alanı da yok.
- Karşılaştırmada noktalama, kesme işareti, inceltme (^), büyük/küçük harf ve boşluk yok sayılır; harf farkı eler.

## Yayından önce bakılması gerekenler

1. **İki kaynak tam bağımsız değil.** Bazı dizgi hatalarını ortak taşıyorlar («mağfiret» yerine «mağrifet», 48:4'ün
   yarıda kesilmesi), yani muhtemelen aynı dijital dizgiden geliyorlar. Görülen hatalılar elendi; görülmeyen kalmış
   olabilir. Yayından önce basılı/eleştirmeli bir nüshadan göz kontrolü yapılmalı.
2. **Dil eski.** «Deki», «halâl», «iyman edib» gibi yazımlar bilerek aynen bırakıldı. Canlıdaki 58 ayet ise günümüz
   Türkçesine uyarlanmış; uygulamada iki üslup yan yana görünecek.
3. **İlmi kontrol yapılmadı.** Dosyada tümü `reviewed: false`. Ayet seçimi (bağlamsız okunabilirlik) editöryel bir tercihtir.

## Panele aktarma

Panelde toplu içe aktarma yok. Her öğe panelden ya da `POST /admin/v1/content-items` ile (oturum + CSRF) girilir;
gövde: `{"kind", "text", "reference", "source"}`. `id` ve `reviewed` alanları gönderilmez; kimliği panel verir.

**Dikkat:** API'ye ya da panele kaydetmek öğeyi doğrudan onaylı sayar ve otomatik yayını sıraya alır
(`ContentItemService.create` → `Approvals.saved`). Taslak olarak bekletme yok: içerik kontrolü **kaydetmeden önce** bitmeli.
Aynı dosya ikinci kez aktarılırsa kayıtlar çoğalır.

## Uyuşmayanlar (Vikikaynak ≠ kuranmeali.com)

- Fâtiha 1:6-7: 7. ayet: «yoluna değil. }}» ≠ «»
- Bakara 2:21: 21. ayet: «korunup» ≠ «korunur»
- Bakara 2:115: 115. ayet: «Allahın» ≠ «Allahım»
- Bakara 2:127: 127. ayet: «İsmaille» ≠ «İsmailde»
- Bakara 2:128: 128. ayet: «müslüman» ≠ «müsliman»
- Bakara 2:164: 164. ayet: «hayvanatı» ≠ «hayvanati»
- Bakara 2:177: 177. ayet: «iman» ≠ «iyman»
- Bakara 2:208: 208. ayet: «iman» ≠ «iyman»
- Bakara 2:218: 218. ayet: «iman» ≠ «iyman»
- Bakara 2:245: 245. ayet: «katlayıversin,» ≠ «katlayıverirsin,»
- Bakara 2:254: 254. ayet: «iman» ≠ «iyman»
- Bakara 2:257: 257. ayet: «iman» ≠ «iyman»
- Bakara 2:261: 261. ayet: «vasi’dir» ≠ «vası’dır»
- Bakara 2:262: 262. ayet: «kakmayı» ≠ «kakmayi»; «indinde» ≠ «ındında»
- Bakara 2:264: 264. ayet: «iman» ≠ «iyman»
- Bakara 2:267: 267. ayet: «iman» ≠ «iyman»
- Bakara 2:280: 280. ayet: «eğer bilirseniz.» ≠ «»
- Âl-i İmrân 3:8: 8. ayet: «erdirdikten» ≠ «irdirdikten»; «kaydırma» ≠ «yamıltma»; «vehham» ≠ «vehhab»
- Âl-i İmrân 3:9: 9. ayet: «olmayan» ≠ «olmıyan»
- Âl-i İmrân 3:15: 15. ayet: «Rab’lerinin» ≠ «rablarının»
- Âl-i İmrân 3:16: 16. ayet: «iman» ≠ «iyman»
- Âl-i İmrân 3:27: 27. ayet: «hesapsız» ≠ «hisabsız»
- Âl-i İmrân 3:51: 51. ayet: «Rabbim» ≠ «Rabbım»; «Rabbiniz’dir,» ≠ «Rabbınızdır,»
- Âl-i İmrân 3:53: 53. ayet: «iman» ≠ «iyman»; «şimdi» ≠ «imdi»
- Âl-i İmrân 3:102: 102. ayet: «iman» ≠ «iyman»
- Âl-i İmrân 3:103: 103. ayet: «uyanıp» ≠ «uyanıb»
- Âl-i İmrân 3:133: 133. ayet: «Rabbiniz’den» ≠ «Rabbınızdan»
- Âl-i İmrân 3:135: 135. ayet: «vakit» ≠ «vakıt»
- Âl-i İmrân 3:136: 136. ayet: «Rab’lerinden» ≠ «Rablarından»
- Âl-i İmrân 3:145: 145. ayet: «olmakdıkça» ≠ «olmadıkça»; «va’desile» ≠ «va’desiyle»; «veriniz,» ≠ «veririz,»
- Âl-i İmrân 3:173: 173. ayet: «imanlarını» ≠ «iymanlarını»
- Âl-i İmrân 3:185: 185. ayet: «tadacak,» ≠ «tatacak,»
- Âl-i İmrân 3:191: 191. ayet: «korur.» ≠ «kour»
- Âl-i İmrân 3:193: 193. ayet: «imana» ≠ «iymana»; «Rabbiniz’e iman» ≠ «Rabbınıza iyman»; «iman» ≠ «iyman»
- Âl-i İmrân 3:194: 194. ayet: «vaadettiklerini» ≠ «va’dettiklerini»; «şüphe» ≠ «şübhe»
- Nisâ 4:1: 1. ayet: «kümeleri!» ≠ «kömeleri!»; «Rabbiniz’e» ≠ «Rabbınıza»
- Nisâ 4:27: 27. ayet: «yamuklukla» ≠ «yamıklıkla»
- Nisâ 4:29: 29. ayet: «iman» ≠ «iyman»
- Nisâ 4:32: 32. ayet: «nasib» ≠ «nasıb»; «nasib» ≠ «nasıb»
- Nisâ 4:58: 58. ayet: «vakit» ≠ «vakıt»
- Nisâ 4:59: 59. ayet: «iman» ≠ «iyman»; «Âhiret» ≠ «Âhıret»
- Nisâ 4:114: 114. ayet: «fısıldaşmalarının» ≠ «fızıldaşmalarının»
- Nisâ 4:122: 122. ayet: «» ≠ «İyman edib de iyi iyi işler yapan kimselere gelince yarın onları altından irmaklar akar Cennetlere koyacağız, ebediyyen onlar da kalacaklar.»
- Nisâ 4:135: 135. ayet: «iman» ≠ «iyman»; «durup» ≠ «durub»; «edip» ≠ «edib»
- Nisâ 4:146: 146. ayet: «edip» ≠ «edib»; «sarılıp» ≠ «sarılıb»; «hâlis» ≠ «hâlıs»
- Nisâ 4:147: 147. ayet: «iman» ≠ «iyman»
- Nisâ 4:149: 149. ayet: «şüphe» ≠ «şübhe»
- Mâide 5:8: 8. ayet: «» ≠ «Ey o bütün iyman edenler! Allah için duran hâkimler, adâlet nümunesi şahidler olunuz ve sakın bir kavme buğzunuz sizi adaletsizliğe sevk etmesin, adâlet edin takvaya en yakın olan odur,»; «mütteki» ≠ «müttekı»
- Mâide 5:9: 9. ayet: «iman edip» ≠ «iyman edib»; «vaad» ≠ «va’d»
- Mâide 5:16: 16. ayet: «izni ile» ≠ «iznile»
- Mâide 5:35: 35. ayet: «iman» ≠ «iyman»; «erebilesiniz.» ≠ «irebilesiniz»
- Mâide 5:39: 39. ayet: «edip» ≠ «edib»
- Mâide 5:98: 98. ayet: «hakikaten şedid’ül-ikabdır» ≠ «hakıkaten şedidül’ıkabdır»; «hakikaten» ≠ «hakıkaten»
- En'âm 6:13: 13. ayet: «işiten» ≠ «işiden»
- En'âm 6:32: 32. ayet: «Âhiret» ≠ «Âhıret»
- En'âm 6:38: 38. ayet: «kitâpda» ≠ «kitâbda»; «Rablerine haşrolunurlar.» ≠ «Rablarına haşolunurlar»
- En'âm 6:54: 54. ayet: «iman» ≠ «iyman»; «Rabbiniz» ≠ «rabbınız»; «edip» ≠ «edib»
- En'âm 6:59: 59. ayet: «kitap-ı» ≠ «kitabı»
- En'âm 6:95: 95. ayet: «söylüyorum» ≠ «söyliyorum»
- En'âm 6:97: 97. ayet: «sebep» ≠ «sebeb»; «tafsil» ≠ «tafsıl»
- En'âm 6:99: 99. ayet: «dalından» ≠ «tal’ından»; «vakit,» ≠ «vakıt,»; «iman» ≠ «iyman»
- En'âm 6:102: 102. ayet: «ibda» ≠ «şey’e»
- En'âm 6:104: 104. ayet: «Hakikat Rabbinizden» ≠ «Hakıkat Rabbınızdan»; «basiretler» ≠ «basıretler»
- En'âm 6:115: 115. ayet: «Rabbinin» ≠ «Rabbının»
- En'âm 6:122: 122. ayet: «çıkamayacak» ≠ «çıkamıyacak»
- En'âm 6:127: 127. ayet: «Rablerinin indinde» ≠ «rablarının ındinde»
- En'âm 6:132: 132. ayet: «Rabbin» ≠ «rabbın»
- En'âm 6:151: 151. ayet: «Rabbiniz» ≠ «rabbınız»; «fevahişe:» ≠ «fevahışe:»
- En'âm 6:152: 152. ayet: «ahdini» ≠ «ahdını»
- En'âm 6:153: 153. ayet: «takip» ≠ «ta’kıb»; «takip» ≠ «ta’kıb»; «saptırıp» ≠ «saptırıb»
- En'âm 6:162: 162. ayet: «ibadetlerim,» ≠ «ıbadetlerim,»
- En'âm 6:165: 165. ayet: «fevkine» ≠ «fevkına»; «Rabbin» ≠ «rabbın»
- Hac 22:65: 65. ayet: «hakıkaten» ≠ «hakikaten»; «müsahhar» ≠ «musahhar»; «hakıkaten» ≠ «(*) Hakikaten»
- Mü'minûn 23:97-98: 97. ayet: «dürtüşmelerinden» ≠ «dürtüştürmelerinden»
- Neml 27:40: 40. ayet: «ilim» ≠ «ılim»
- Neml 27:73: 73. ayet: «sahibidir» ≠ «sahıbidir»
- Tegâbün 64:4: 4. ayet: «sir» ≠ «sirr»
- İnsân 76:25-26: 25. ayet: «ikindileyin.» ≠ «ikindiyin»
- İnşirâh 94:7-8: 8. ayet: «Rabb’ine» ≠ «rabbına»
- Beyyine 98:7: 7. ayet: «iman» ≠ «iyman»
- Asr 103:1-3: 1. ayet: «Asra yemin» ≠ «Kasem»; «» ≠ «Asra»
- Nasr 110:3: 3. ayet: «Rabbi’ne» ≠ «Rabbına»
- İhlâs 112:1-4: 1. ayet: «tektir.» ≠ «(Ehad) dir»
- Felak 113:1-5: 1. ayet: «De» ≠ «Di»
- Nâs 114:1-6: 1. ayet: «Rabb’ine» ≠ «Rabbına»

## Diğer elenenler

- Fâtiha 1:2-3: cümle tamamlanmıyor (virgülle bitiyor)
- Bakara 2:44: belli bir topluluğa hitap (bağlam gerekir)
- Bakara 2:112: «hayır:» ile bir iddiaya cevap veriyor
- Bakara 2:156: öncesine bağlı yarım cümle («ki ...»)
- Bakara 2:157: «işte onlar» öncesine bağlı
- Bakara 2:185: uzun (470 karakter > 400)
- Bakara 2:216: savaş hükmü
- Bakara 2:255: uzun (490 karakter > 400)
- Bakara 2:276: faiz hükmü ve inkârcılara dair
- Âl-i İmrân 3:14: dünyevî arzular sıralaması; kartta yanlış anlaşılabilir
- Âl-i İmrân 3:17: öncesine bağlı sıralama (yarım cümle)
- Âl-i İmrân 3:101: belli bir duruma hitap
- Âl-i İmrân 3:108: «İşte bunlar» öncesine bağlı
- Âl-i İmrân 3:138: «Bu» öncesine bağlı
- Âl-i İmrân 3:146: savaş bağlamı
- Âl-i İmrân 3:147: savaş bağlamı
- Âl-i İmrân 3:148: «kendilerine» öncesine bağlı
- Âl-i İmrân 3:159: «Deme ki» ifadesi şüpheli
- Âl-i İmrân 3:174: savaş sonrası anlatım
- Âl-i İmrân 3:192: duanın devamı, tek başına eksik
- Âl-i İmrân 3:195: uzun (518 karakter > 400)
- Âl-i İmrân 3:198: «Lâkin» ile öncesine bağlı
- Âl-i İmrân 3:200: cihad/nöbet bağlamı
- Nisâ 4:79: bağlam gerektirir
- Nisâ 4:85: metin şüphesi: iki kaynakta ortak dizgi hatası («şefahat»)
- Nisâ 4:86: metin şüphesi: iki kaynakta ortak dizgi hatası («verildği»)
- En'âm 6:163: 6:162'nin devamı
- A'râf 7:43: uzun (423 karakter > 400)
- A'râf 7:96: geçmiş toplulukların kıssası
- A'râf 7:128: Musa kıssası (bağlam)
- A'râf 7:156: Musa kıssası (bağlam)
- A'râf 7:206: «Zira» ile öncesine bağlı
- Enfâl 8:4: «işte hakka mü’minler onlar» öncesine bağlı
- Enfâl 8:33: Mekke müşriklerine dair (bağlam)
- Enfâl 8:46: savaş bağlamı
- Enfâl 8:53: «Bu, şundan» öncesine bağlı
- Yûnus 10:63: 10:62'nin devamı
- Yûnus 10:64: 10:62-63'ün devamı
- Yûnus 10:85: kıssa anlatımı
- Yûnus 10:86: kıssa anlatımı, yarım cümle
- Hûd 11:3: metin şüphesi: iki kaynakta ortak dizgi hatası («mağrifet»)
- Hûd 11:61: metin şüphesi: iki kaynakta ortak dizgi hatası («mağrifet»)
- Yûsuf 12:53: Yusuf kıssasında bir kişinin sözü
- Yûsuf 12:64: kıssa diyaloğu
- Yûsuf 12:87: kıssa diyaloğu
- Yûsuf 12:90: kıssa diyaloğu
- Ra'd 13:24: meleklerin cennet ehline sözü (bağlam)
- İbrâhîm 14:32: metin şüphesi: iki kaynakta ortak dizgi hatası («muhassar»)
- İbrâhîm 14:33: metin şüphesi: iki kaynakta ortak dizgi hatası («muhassar»)
- İbrâhîm 14:41: metin şüphesi: iki kaynakta ortak dizgi hatası («mağrifet»)
- Nahl 16:128: «zira» ile öncesine bağlı
- İsrâ 17:7: İsrailoğulları’na dair
- İsrâ 17:27: «Çünkü» ile öncesine bağlı
- İsrâ 17:30: «Çünkü» ile öncesine bağlı
- İsrâ 17:109: öncesine bağlı («Ve ağlıyarak ...»)
- Kehf 18:23-24: 23. ayet Vikikaynak kaynağında yok
- Kehf 18:39: kıssa diyaloğu
- Enbiyâ 21:83: Arapça dua çevrilmeden bırakılmış
- Enbiyâ 21:87: Arapça dua çevrilmeden bırakılmış
- Enbiyâ 21:88: 21:87'nin devamı
- Enbiyâ 21:89: Arapça dua çevrilmeden bırakılmış
- Hac 22:34-35: kurban hükmü
- Hac 22:37: kurban hükmü
- Mü'minûn 23:3: öncesine bağlı sıralama
- Mü'minûn 23:8: öncesine bağlı sıralama
- Mü'minûn 23:12-14: ara cümle eksik görünüyor
- Mü'minûn 23:109: öncesine bağlı yarım cümle
- Nûr 24:22: metin şüphesi: iki kaynakta ortak dizgi hatası («mağrifet»)
- Nûr 24:31: uzun (691 karakter > 400)
- Nûr 24:38: «Çünki» ile öncesine bağlı
- Furkân 25:70: istisna cümlesi («Ancak ...»)
- Neml 27:19: Süleyman kıssası, «O da bunun sözünden» öncesine bağlı
- Neml 27:62: «Yoksa» ile öncesine bağlı
- Kasas 28:16: Musa kıssası (bağlam)
- Kasas 28:24: Musa kıssası (bağlam)
- Ankebût 29:62: cümlede eksik/bozuk ifade
- Rûm 30:23: metin şüphesi: iki kaynakta ortak dizgi hatası («eşitecek»)
- Rûm 30:40: putperestlerle tartışma bağlamı
- Rûm 30:50: metin şüphesi: iki kaynakta ortak dizgi hatası («ölülerin diriltir»)
- Lokmân 31:19: «eşekler sesi» ifadesi
- Lokmân 31:34: metin şüphesi: iki kaynakta ortak dizgi hatası («ne kazanacağımı»)
- Secde 32:17: «Şimdi» ile öncesine bağlı
- Ahzâb 33:35: metin şüphesi: iki kaynakta ortak dizgi hatası («mağrifet»)
- Ahzâb 33:48: kâfir ve münafıklar bağlamı
- Ahzâb 33:71: metin şüphesi: iki kaynakta ortak dizgi hatası («mağrifet»)
- Sebe' 34:1: cümle tamamlanmıyor («:» ile bitiyor)
- Sebe' 34:46: Peygamber’e yöneltilen ithama cevap
- Fâtır 35:30: «Çünkü» ile öncesine bağlı
- Fâtır 35:34: cennet ehlinin sözü; tırnak kapanmıyor
- Yâsîn 36:83: metin şüphesi: iki kaynakta ortak dizgi hatası («dördürülüp»)
- Sâd 38:35: metin şüphesi: iki kaynakta ortak dizgi hatası («mağrifet»)
- Zümer 39:36: cümle tamamlanmıyor (virgülle bitiyor)
- Mü'min 40:7: metin şüphesi: iki kaynakta ortak dizgi hatası («mağrifet»)
- Mü'min 40:44: kıssa diyaloğu
- Fussilet 41:35: «O rütbeye» öncesine bağlı
- Zuhruf 43:13-14: «Ki sırtlarına ...» yarım cümle
- Ahkâf 46:15: uzun (455 karakter > 400)
- Muhammed 47:7: savaş bağlamı
- Fetih 48:4: ayetin ikinci yarısı eksik
- Zâriyât 51:17-18: öncesine bağlı
- Zâriyât 51:19: öncesine bağlı
- Zâriyât 51:22: cümle eksik görünüyor
- Rahmân 55:29: Arapça ibare çevrilmeden bırakılmış
- Hadîd 57:16: metin şüphesi: iki kaynakta ortak dizgi hatası («çoşsun»)
- Mümtehine 60:4: uzun (512 karakter > 400)
- Tahrîm 66:8: uzun (459 karakter > 400)
- Nûh 71:10-12: Nuh kıssası («Gelin dedim»)
- Tîn 95:4: yeminin cevabı («Ki ...»)

## Vikikaynak sayfa sürümleri (oldid)

1: 74415, 2: 74416, 3: 74417, 4: 114726, 5: 74319, 6: 115249, 7: 74652, 8: 74653, 9: 74654, 10: 74655, 11: 74656, 12: 74657, 13: 74658, 14: 74659, 15: 74660, 16: 74661, 17: 74662, 18: 74663, 19: 82390, 20: 150727, 21: 74666, 22: 74667, 23: 74651, 24: 74650, 25: 74649, 26: 150735, 27: 158621, 28: 150717, 29: 74731, 30: 74730, 31: 74729, 32: 74728, 33: 74727, 34: 74726, 35: 74725, 36: 150714, 37: 74723, 38: 74722, 39: 74721, 40: 150733, 41: 115252, 42: 74718, 43: 150726, 44: 150741, 45: 74714, 46: 150742, 47: 97199, 48: 74711, 49: 74710, 50: 74709, 51: 74708, 52: 74707, 53: 150740, 54: 116881, 55: 114722, 56: 114724, 57: 74646, 58: 74645, 59: 74644, 60: 74643, 62: 74420, 63: 74327, 64: 74329, 66: 74333, 67: 74335, 68: 74337, 70: 74343, 71: 150734, 73: 74349, 76: 74355, 79: 74361, 84: 74371, 87: 74377, 89: 74381, 90: 74642, 91: 74641, 92: 74640, 93: 74639, 94: 74383, 95: 74637, 96: 74636, 98: 74388, 103: 74390, 107: 74398, 110: 74404, 112: 74408, 113: 74410, 114: 74412
