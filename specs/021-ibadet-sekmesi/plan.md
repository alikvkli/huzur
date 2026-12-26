# Plan 021: İbadet sekmesi

## Mimari
Yeni VakitKit modeli gerekmez; ekran mevcut durumları okur ve mevcut `AppModel` eylemlerini çağırır.

### Gezinme
- `MainTab.dhikr` yerine `.worship`. Kayıtlı `"dhikr"` ham değeri `.worship`'e çevrilir.
- `WorshipRoute { prayer, fasting, hatim, dhikr }`; `VakitApp` tek `worshipPath: [WorshipRoute]` tutar. `showingFasting` ve hatim karşılığı kalkar, bildirim ve widget hedefleri bu yolu kurar. Hedef, sekmeler hazır olunca uygulanır (`tabsAreReady`).
- Hedef ekranlar (`PrayerTrackingView`, `FastingView`, `HatimView`, `DhikrCounterView`) bu yığına itilir. Sayacın içeride kurduğu atmosfer, sekme çubuğu rengi ve ekran açık tutma davranışı itilmiş hâlde de korunur.

### Görünümler (`App/Sources/Views/Worship/`)
- `WorshipView`: kök, `TimelineView` ile gün ve vakit sınırı, atmosfer zemini, `.replaySuspended()`.
- `WorshipSection`: başlık, sağ bilgi, içerik; AX düzeni burada.
- `PrayerSection`, `FastingSection`, `HatimSection`, `DhikrSection`. Oruç günü düğmeleri ve borca ekleme sorusu `FastingView` ile ortak bileşendir; kopyalanmaz.
- `HomeView`'dan takip satırları ve oruç, hatim gezinmesi çıkarılır.

## Test
- Birim: görünür bölümler ve sekme, `dhikr` göçü, hatim seçimi, hedef yönlendirme.
- UI: `IbadetUITests` (AC-1…AC-5, AC-7). Zikirmatik, oruç, hatim, namaz ve alt gezinme testlerinin girişleri yeni sekmeye taşınır.

## Riskler
- Zikirmatik bir dokunuş uzaklaşır. "Devam et" kaydırmadan görünür, widget doğrudan sayacı açar.
- Oturum kaydı kökte durunca bu ekranın kullanımı kayıtlardan izlenemez. Bilinçli seçimdir.
- #224 ayrı yayımlanırsa oruç bir süre Vakitler'deki satırdan açılır; satırlar bu işle kalkar.
