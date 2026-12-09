# Panel tasarım dili (v2)

Onay: kullanıcı, 2026-12-09 ("bu tasarım dilini sevdim"). Referans: [`mockup.html`](mockup.html). Gerçek Ant Design 5 ile yazılmış, tıklanabilir bir taslak.

## İlkeler
1. **Ant Design bileşenleri kullanılır.** El yapımı taklit yazılmaz. Her veri, ona en uygun bileşenle gösterilir. Hep aynı liste ve form kalıbına dönülmez.
2. **Az yazı, büyük simge.** Sayfalarda açıklama cümlesi yazılmaz. Gerekirse açıklama `Tooltip` içinde verilir. Menü simgeleri 18 px, liste avatarları 40–44 px.
3. **Yöneticiyi yormaz.** Onay kutusu, gözden geçirme ekranı ve "emin misin" penceresi yoktur. Tek istisna silme: `Popconfirm` kullanılır. Kaydedince `message.success('Kaydedildi')` gösterilir, işlem bu kadar.
4. **Düzenleme yerinde yapılır.** Bir öğeye tıklayınca sağda `Drawer` açılır, `Kaydet` düğmesi Drawer'ın `extra` alanındadır.
5. **Dil:** Teknik terim kullanılmaz. Hata mesajı iki parçadır: ne oldu ve ne yapmalı.

## Tema (ConfigProvider)
```js
theme: {
  token: { colorPrimary: '#c96442', borderRadius: 10, colorBgLayout: '#f7f5f0',
           fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif' },
  components: { Layout: { siderBg: '#fff' },
                Menu: { itemHeight: 44, iconSize: 18, itemSelectedBg: '#f6e7e0' } }
}
```
Kartlar `bordered:false`, beyaz zemin üzerinde durur. Ayet rengi `#c96442`, hadis rengi `#5b8c6a`. Avatar zeminleri bu iki rengin açık tonlarıdır (`#f6e7e0`, `#e5efe8`). Nötr avatar zemini `#f3efe8`. Bunların dışında renk eklenmez.

## İskelet
- `Layout.Sider` 196 px, beyaz. Üstte logo (`AppIcon.svg`, 32 px) ve "Huzur" yazısı. Altında `Menu` gelir, iki grup arasında `divider` bulunur.
- `Layout.Header` saydam, 64 px. Solda sayfa başlığı (`Typography.Title level 3`). Sağda yayın durumu (`Tag` success + `CheckCircleFilled`, "Uygulama güncel"; yayın sürerken `SyncOutlined spin`) ve kullanıcı `Avatar`/`Dropdown` (çıkış).
- `Layout.Content`: padding 24 px, kaydırma burada yapılır.

## Sayfa → bileşen eşlemesi
| Sayfa | Ana bileşenler |
|---|---|
| Ayet ve Hadis | Solda `Calendar` (`fullscreen:false`). Gün hücresinde `Badge` noktası: ayet, hadis ya da boş gün. Sağda "Bu hafta" `Card` + `List` (Avatar 40, başlıkta künye, açıklamada tek satırlık metin). Tümü için `Segmented` (Tümü/Ayet/Hadis) + `Input.Search` + `List` sayfalama. Düzenleme `Drawer` içinde: `Segmented` tür seçimi, `TextArea`, künye, `DatePicker` (opsiyonel gün). |
| Zikirler | `Card` ızgarası (3 sütun). Her kartta `Progress type=circle`, ortasında hedef sayısı, altında zikrin adı. Kart `actions`: düzenle, sil. Sonda kesik çizgili "Yeni zikir" kartı. |
| Ramazan | Yıl başına `Card`. İçinde `Timeline` (başlangıç, Kadir, arife, bayram) ve tarih aralığı için `DatePicker.RangePicker`. |
| Duyurular | `List` + durum `Badge`'i (yayında / planlandı / bitti). Düzenleme `Drawer` içinde: `TextArea`, `RangePicker`, en düşük sürüm. |
| Ezan Sesleri | `Upload.Dragger` + oynatılabilir `List` (dairesel oynat düğmesi, süre). |
| Vakitler | Üstte şehir `Select` ve `Steps` (6 vakit, şu anki vakit seçili). Altta `Form` (vertical, 2 sütun): yöntem `Select`, ikindi `Segmented`, kerahat süreleri `Slider` (0–60 dk, marks), temkinler `InputNumber` (dk), ayet/hadis saati `TimePicker`. |
| Metinler | Ekran gruplarına göre `Tabs` (Ana ekran, Bildirimler, Ramazan…) + `Input.Search`. Değiştirilmiş metinler `Badge` ile işaretli `List`. Satırda inline `Typography.Paragraph editable`, değişiklik sıfırlanabilir. |
| Özellikler | `Card` ızgarası (3 sütun). Her kartta Avatar 44 (simge) + ad + `Switch`. |
| Şehirler | `Table` (plaka, ad, enlem, boylam, rakım; inline düzenleme) + öne çıkan için `Switch`. |
| Kullanım | `Statistic` satırı + `Segmented` (gün/sürüm/iOS) + tablo. |

Boş durum: `Empty` ve tek bir birincil düğme. Yükleniyor: `Skeleton`. Hata: `Alert` (ne oldu ve ne yapmalı).
