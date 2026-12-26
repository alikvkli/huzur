# Plan 019: Kaza orucu takibi ve Ramazan oruç günleri

## Mimari

### VakitKit (`swift test`)
- **`Tracking/FastingLedger.swift`**: `remaining`, `performedByYear: [String: Int]`; `set`, `performOne`, `undo`. `QadaLedger` ile aynı desen. O tür `ObligatoryPrayer` anahtarlıdır; ortak tür çıkarılmaz.
- **`Tracking/FastingLog.swift`**: `enum FastMark { fasted, missed }`, `marks: [DayKey: FastMark]`, `linkedDays: Set<DayKey>`. `canMark(_:on:now:maghrib:timeZone:)`, dönem içi sayım ve `prune`.
- **`Tracking/FastingStore.swift`**: `FastingState { enabled = true, reminderEnabled = false, ledger, log }`; App Group anahtarı `fasting.state.v1`. `TrackingState`'e eklenmez: silme ve açma birbirinden bağımsızdır. İşaret ile borcu birlikte değiştiren kurallar (`mark`, `addToDebt`, `clearMark`) `FastingState` üzerindedir; tutarlılık tek yerde sınanır.
- `DayKey` ve `CivilDate` arasında küçük bir dönüştürücü eklenir. Ramazan aralığı `RamadanCalendar`'dan gelir. Bittikten sonraki dönem için "süren ya da son biten Ramazan" sorgusu eklenir.
- **Bildirim**: `PlannedNotification.Kind.fasting`. `NotificationPlanner.plan` isteğe bağlı bir kişisel hatırlatma listesi alır; planlayıcı oruç durumunu bilmez. Dini gün hatırlatmaları gibi 14 günlük ufkun dışına kurulabilir. Yer açma mantığı dini günlerle ortak bir yardımcıya taşınır; `last` ve yedek bildirim hesabı değişmez. Spec 020 aynı girişi kullanır.

### App
- `AppModel`: `fasting` durumu, `updateFasting`, silme; borç ya da anahtar değişince bildirim planı yenilenir. Bütün `plan(...)` çağrıları (arka plan yenilemesi dahil) aynı hatırlatmaları geçirir; aksi hâlde yenileme hatırlatmayı siler.
- `Views/Tracking/FastingView.swift`, `Views/Settings/FastingSettingsView.swift`; `HomeView` ve `SettingsView`'a birer satır. `HomeView`'daki giriş, namaz takibi koşulundan bağımsızdır.
- `NotificationScheduler`: yeni kategori. `NotificationOpenDelegate`: bildirime dokununca oruç ekranı açılır.
- **`SessionRecording`**: Sayaçlı askıya alma ve `.replaySuspended()` görünüm değiştiricisi. SDK'da duraklatma yoktur (0.6.0: yalnızca `start` / `stop`). `stop` bekleyen veriyi siler; ekrandan çıkınca yeni oturum başlar. `refresh()` askı sürerken başlatmaz. Sayaç, iç içe sayfalarda erken başlamayı önler.

### Metinler
String Catalog, `docs/platform/seed/copy.json` ve test paketi aynı anahtarlarla güncellenir (sözleşme §8.3). API tohumu `huzur-admin-api` deposunda ayrı değişikliktir; anahtar yoksa uygulama katalog metnini kullanır, yayını bekletmez.

### Gizlilik metinleri
Gizlilik politikası (`docs/privacy` ve `site`), `metadata-tr.md`, Ekran kaydı ayar metni ve spec 018 FR-003 oruç ekranında kaydın durduğunu söyler.

## Riskler
- `onAppear` gezinme animasyonundan önce, `onDisappear` sonra çalışır; hızlı geri dönüşte sayaç eşlenmezse kayıt kapalı kalabilir. Birim ve UI testiyle sınanır.
- Bildirim planına yer açma ortaklaştırılırken dini gün davranışı bozulabilir; mevcut testler değişmeden geçmelidir.
- 2027 için hatırlatma anı 9 Ocak'tır. Sürüm bundan sonra çıkarsa hatırlatma ilk kez 2028 Ramazan'ı için kurulur.
