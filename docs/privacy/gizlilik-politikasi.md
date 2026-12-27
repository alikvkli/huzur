# Vakit Gizlilik Politikası

Son güncelleme: 27 Aralık 2026

Bu politika Vakit’in Android ve iOS sürümlerini kapsar. Vakit, namaz vakitlerini ve kıble yönünü cihazınızda hesaplar. Uygulama hesap açmanızı gerektirmez ve reklam içermez.

## Konumunuz
- İzin verirseniz Vakit yaklaşık veya hassas konumunuzu yalnızca namaz vakitlerini ve kıble yönünü hesaplamak için kullanır.
- Hesaplama cihazınızda yapılır. Vakit konumunuzu sunucuya göndermez. Konum iznini cihazınızın ayarlarından kaldırabilirsiniz.
- Konum izni vermek istemezseniz şehrinizi listeden seçebilirsiniz.

## Cihazınızdaki kayıtlar
Android’de namaz, oruç ve hatim takibi kayıtlarınız, zikir sayılarınız ve tercihleriniz cihazınızda tutulur. Vakit bu kayıtları kullanım istatistiklerine eklemez. Ekranda görünen kayıtların ekran görüntülerinde yer alıp almadığı "Uygulama iyileştirme verileri" bölümünde, hatim grubunda paylaşılanlar "Hatim grubu" bölümünde anlatılır. Android ayarlarından uygulama verilerini temizleyerek bu kayıtları silebilirsiniz.

## Bildirimler
Ezan ve hatırlatma bildirimleri cihazınızda planlanır. Android’de izin verirseniz Vakit, belirlediğiniz vakitte alarm çalabilir ve kilit ekranında tam ekran uyarı gösterebilir. Bildirimleri cihaz ayarlarından yönetebilirsiniz. İsteğe bağlı kullanım istatistikleri, bildirim izninin açık olup olmadığını içerir.

## Uygulamanın internetten aldığı içerik
Vakit, günün ayetini ve hadisini, dini gün takvimini, duyuruları, bazı ayarları, görselleri ve videoları kendi sunucumuzdan indirir.
- Vakit, içerik isteklerine konumunuzu veya cihaz kimliğinizi eklemez. İnternet bağlantısı sırasında sunucu IP adresinizi görür.
- Vakit, imzalı içerik listelerini kullanmadan önce dijital imzayı doğrular.
- İnternet yoksa ya da Düşük Veri modu (Android’de Veri Tasarrufu) açıksa uygulama cihazdaki son içerikle çalışmaya devam eder.

## Anonim kullanım istatistiği
"Anonim kullanım istatistiği" **varsayılan olarak açıktır** ve Ayarlar'dan kapatılabilir. Bu ayar açıkken Vakit, özelliklerin ne sıklıkla kullanıldığını anlamak için tamamlanmış günlere ait aşağıdaki sayaçları ve durum bilgilerini HTTPS üzerinden sunucumuza göndermeyi günde en fazla bir kez dener:

| Toplam | Anlamı |
|---|---|
| `app_open` | Uygulamanın kaç kez açıldığı |
| `qibla_open` | Kıble ekranının kaç kez açıldığı |
| `notif_permission_on` | Bildirim izninin açık olup olmadığı (0/1) |
| `ramadan_mode_on` | Ramazan modunun açık olup olmadığı (0/1) |
| `widget_installed` | En az bir widget kurulu olup olmadığı (0/1) |

Bu istatistiklerle birlikte ilgili gün, uygulama sürümü, platform (Android veya iOS) ve işletim sisteminin ana sürümü gönderilir.
- Cihaz kimliği, reklam kimliği, konum ya da kullanıcı adı gönderilmez.
- Sunucu sayaçları gün, uygulama sürümü, platform ve işletim sistemi ana sürümüne göre toplar. Tek tek gönderimleri saklamaz.
- Sunucu, kötüye kullanımı önlemek için IP adresinizden tek yönlü bir özet üretir. Bu özeti en fazla 24 saat geçici bellekte tutar. İstatistik kayıtlarında IP adresinizi saklamaz.
- Seçeneği istediğiniz zaman Ayarlar'dan kapatabilirsiniz; kapalıyken kullanım istatistikleri gönderilmez.

## Uygulama iyileştirme verileri
Android ve iOS sürümlerinde bu ayar **varsayılan olarak açıktır** ve Ayarlar'dan kapatılabilir. Bu ayar açıkken Vakit, sorunları bulmak ve uygulamayı geliştirmek için uygulama içindeki ekran görüntülerini ve dokunduğunuz yerleri sunucumuza gönderir. Diğer uygulamalar ve ana ekranınız kaydedilmez.
- Şehriniz, kıble dereceniz ve yazdığınız metinler görüntü cihazınızdan çıkmadan kapatılır.
- Namaz, kaza ve zikir ekranları kapatılmaz: işaretleriniz, kaza sayılarınız ve zikirleriniz ekran görüntüsünde yer alır.
- Geri bildirim gönderirseniz ya da bir ankete yanıt verirseniz yazdıklarınız sunucumuza iletilir ve bu verilerle birlikte incelenir. Göndermediğiniz sürece bir şey iletilmez.
- İbadet sekmesi ile oruç ve hatim ekranları açıkken kayıt tamamen durur; görüntü ve dokunma bilgisi gönderilmez.
- Vakit saatleri ve kıble kadranı görüntüde kalır. Bunlardan ve saat diliminden bulunduğunuz bölge yaklaşık olarak anlaşılabilir.
- Görüntülerle birlikte cihaz modeli, işletim sistemi sürümü, uygulama sürümü, dil, saat dilimi, ekran boyutu, kare hızı ve her kayıt için rastgele üretilen bir numara gönderilir. Adınız, hesabınız veya reklam kimliğiniz gönderilmez. Sunucu bağlantı sırasında IP adresinizi görür.
- Kaydı istediğiniz zaman Ayarlar > Gizlilik > Kullanım istatistiği sayfasındaki "Uygulama iyileştirme verileri" anahtarıyla kapatabilirsiniz. Kapattığınızda kayıt hemen durur ve henüz gönderilmemiş bölüm silinir.
- Kullanım istatistiğini kapattıysanız ve uygulama iyileştirme verileri için ayrıca seçim yapmadıysanız kayıt yapılmaz. iOS’ta Düşük Veri ve Düşük Güç modunda, Android’de Veri Tasarrufu ve Pil Tasarrufu açıkken de kayıt yapılmaz.

## Hatim grubu
Hatim grubu isteğe bağlıdır. Bir grup kurmaz ya da gruba katılmazsanız bu bölümdeki hiçbir bilgi sunucuya gönderilmez. Vakit, grup kurmadan ya da gruba katılmadan önce açık rızanızı ister. Davet kodunu açtığınızda grubun adını göstermek için sunucuya yalnızca kod gönderilir.
- **Tutulan bilgiler:** grubun adı ve süresi, davet kodu, grupta yazdığınız ad, aldığınız ve okudum dediğiniz cüzler, kurucu olup olmadığınız ve grubun son değiştiği gün. Üyeliğinizi tanımak için cihazınızda üretilen rastgele anahtarın yalnızca özeti tutulur.
- **Tutulmayan bilgiler:** konumunuz, telefon numaranız, e-posta adresiniz, rehberiniz, cihaz modeliniz ve cüzü okuduğunuz saat. Gerçek adınızı yazmanız gerekmez.
- **Neden:** cüzlerin grup içinde paylaşılması ve kimin ne okuduğunun üyelere gösterilmesi için. Bu bilgiler reklam ya da istatistik için kullanılmaz.
- **Kim görür:** adınızı ve cüzlerinizi gruptaki üyeler görür. Davet kodunu bilen kişi katılmadan önce yalnızca grubun adını, süresini ve üye sayısını görür. Bir üye grubu bildirirse yönetici grubun adını ve üye adlarını görür, cüzleri görmez.
- **Ne kadar tutulur:** gruptan ayrıldığınızda adınız ve anahtarınızın özeti sunucudan hemen silinir; okuduğunuz cüzler adsız olarak grupta kalır. Kurucu grubu silerse bütün bilgiler hemen silinir. 90 gün boyunca değişmeyen grup kendiliğinden silinir; süren turun bitiş günü daha ilerideyse süre o günden başlar.
- **Rızanızı geri almak:** gruplardan ayrılmanız yeterlidir. Bu bilgilerle ilgili haklarınız için aşağıdaki iletişim adresine yazabilirsiniz.
- Sunucu, kötüye kullanımı önlemek için IP adresinizden tek yönlü bir özet üretir ve bunu en fazla 24 saat geçici bellekte tutar.

## Verilerin paylaşılması
Vakit kullanım istatistiklerini ve ekran kayıtlarını üçüncü taraflarla paylaşmaz, satmaz veya reklam amacıyla kullanmaz. Hatim grubundaki bilgiler yalnızca grubun üyelerine gösterilir. Bir görseli ya da videoyu paylaşmayı seçerseniz içerik, seçtiğiniz uygulamaya aktarılır. Kaydettiğiniz dosyalar siz silene kadar cihazınızda kalabilir.

## Çocuklar
Vakit her yaş grubuna yöneliktir. E-posta adresi veya yaş bilgisi istemez. Hatim grubuna katılanlar bir ad yazar; bu adın gerçek olması gerekmez. Yukarıda açıklanan kullanım istatistiği ve uygulama iyileştirme verileri ayarları tüm yaş grupları için geçerlidir.

## Değişiklikler
Bu metin değişirse güncel hâli bu sayfada yayımlanır.

## İletişim
Sorularınız için https://app.huzur.cloudkit.com.tr/destek/ sayfasına bakabilir veya info@fiberops.com.tr adresine yazabilirsiniz.
