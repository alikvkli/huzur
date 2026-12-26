# Plan 020: Kişisel hatim ve Ramazan mukabelesi

## Mimari

### VakitKit (`swift test`)
Yeni klasör `Sources/VakitKit/Hatim/`:
- **`Hatim.swift`**: `id`, `name?`, `startedOn: DayKey`, `term` (`ramadan(hijriYear)`, `until(DayKey)`, `open`), `completed: Set<Int>`. Geçersiz cüz numarası (1…30 dışı) yüklemede atılır. Haftalık ve aylık ayrı tür değildir; bitiş gününe çevrilir (başlangıç + 6 ve + 29).
- **`HatimPlan.swift`**: Saf hesap. Girdi hatim, bugün ve mukabelede `RamadanPeriod`; çıktı `notStarted`, `active(today, carriedOver)`, `expired(remaining)`, `open(next)`, `complete`. Tam sayı bölmesi kullanılır, `Double` kullanılmaz.
- **`HatimStore.swift`**: `HatimState { enabled = true, reminderEnabled = false, reminderTime, active, finished }`; App Group anahtarı `hatim.state.v1`. Tür başına tek süren hatim, bitirme, silme ve 100 kayıt sınırı burada uygulanır.
- **`HatimReminders.swift`**: Durumdan sıralı kişisel hatırlatma listesi üretir (önce son gün, sonra günlük). `NotificationPlanner`, spec 019'daki girişi kullanır; sıradaki öncelik oruç > hatim son gün > hatim günlük. Yeni tür: `PlannedNotification.Kind.hatim`.

Bitiş tarihi değişince `G`, `startedOn`'dan yeni tarihe kadar yeniden hesaplanır.

### App
- `AppModel`: `hatim` durumu, `updateHatim`; işaret, süre ya da hatırlatma değişince bildirim planı yenilenir. Art arda dokunuşlarda yenileme geciktirilip birleştirilir. Bütün `plan(...)` çağrıları hatim hatırlatmalarını da geçirir.
- `Views/Hatim/`: `HatimView`, `JuzGrid`, `HatimStartView`, `HatimHistoryView`. `JuzGrid` durum ve dokunma eylemi alır, `AppModel` bilmez; grup işi yeniden kullanabilir.
- `Views/Settings/HatimSettingsView.swift`; `HomeView` ve `SettingsView`'a birer satır. Yeni sekme açılmaz.
- `NotificationScheduler` kategorisi, `NotificationOpenDelegate` ile hatim ekranını açma, `.replaySuspended()`.

### Metinler ve gizlilik
Spec 019 planındaki yol izlenir: String Catalog, `seed/copy.json`, test paketi, gizlilik politikası, `site`, App Store metni.

## Riskler
- Ana ekrandaki satır sayısı üçe çıkar (namaz, oruç, hatim). Görsel taslakta denenir; kalabalık görünürse tek "Takip" girişi önerilir ve spec güncellenir.
- Ayet/hadis bildirimi açık kullanıcılarda hatim en çok 5 ayet/hadis yerini alabilir. Plan ufkuna etkisi testte ölçülür.
- Arka plan yenilemesi çalışmazsa günlük hatırlatma 3 gün sonra susar. Bu bilinçli bir seçimdir (HT-FR-031).
