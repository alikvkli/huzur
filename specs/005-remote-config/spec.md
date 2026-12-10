# Spec 005: Remote config ve anonim metrik istemcisi

İlgili: #51 (P-001, anayasa I/II revizyonu + platform sözleşmesi v1) · #26 (T-047, gizlilik etiketi) · #33 (R-004, Ramazan) · #39 (UX-002, ilmi inceleme)
Sözleşme: `docs/platform/contract.md` (v1.1; §1–§6 ile çelişirse §7 geçerlidir) · Bağımlı: `alikvkli/huzur-admin-api` (yayın hattı)

## Neden
Bugün içerik havuzu, Ramazan takvimi, onaylı dini metinler ve şehir koordinatları yalnızca uygulama sürümüyle güncellenebiliyor. Hatalı bir koordinat ya da yeni onaylanan bir Ramazan metni App Store incelemesini beklemek zorunda. Ayrıca hangi özelliklerin gerçekten kullanıldığını bilmiyoruz.

Anayasa I'in 2026-12-08 revizyonu buna iki dar kapı açar: (1) kendi CDN'imizden anonim, Ed25519 ile imzalı, salt-okunur JSON paketleri; (2) kimliksiz, günlük, toplu sayaçlar. Bu spec, iOS tarafında bu iki kapıyı açan istemcileri ve paketlerin uygulamaya nasıl bağlandığını tanımlar. Anayasa II gereği ağ yalnızca iyileştirmedir: uygulama çevrimdışı tam işlevlidir, vakit hesabı ve bildirim planlaması hiçbir koşulda ağa bağlı değildir.

## Terimler
- **Manifest:** `{PUBLIC_BASE_URL}/v1/manifest.json`; her `kind` için sürüm, SHA-256 ve `minAppVersion` taşıyan, imzalı dizin (sözleşme §3.1).
- **Paket (bundle):** `{PUBLIC_BASE_URL}/v1/bundles/{kind}/{version}.json`; değişmez JSON dosyası. `kind` ∈ `config`, `content`, `ramadan`, `copy`, `announcements`, `cities`.
- **Geçerli paket:** imzası doğrulanmış bir manifest'te listelenen, SHA-256'sı eşleşen, `minAppVersion` koşulunu sağlayan ve şeması çözülebilen paket.
- **Etkin değer:** bir `kind` için uygulamanın kullandığı değer; öncelik: geçerli önbellek → gömülü varsayılan.

## Kullanıcı senaryoları
| ID | Senaryo | Öncelik |
|---|---|---|
| RS-1 | Ağ hiç yokken uygulamayı açarım; vakitler, bildirimler, ayet/hadis eksiksiz çalışır. | P1 |
| RS-2 | Yanlış girilmiş bir şehir koordinatı düzeltilir; uygulamayı güncellemeden vakitlerim doğru hale gelir. | P1 |
| RS-3 | Ramazan başlamadan onaylı takvim ve metinler uygulama güncellemesi olmadan gelir. | P1 |
| RS-4 | Eski bir sürüm kullanıyorsam ana ekranda bir kez "Güncelleme var" mesajı görürüm; uygulama çalışmaya devam eder. | P2 |
| RS-5 | Ayarlar'dan anonim kullanım istatistiğini kapatırım; o andan sonra hiçbir sayaç gönderilmez. | P1 |
| RS-6 | Kısa bir duyuru (ör. "Kadir gecesi bu akşam") ana ekranda tek satır olarak görünür. | P2 |

## Gereksinimler

### İndirme ve doğrulama (`RemoteConfigClient`, HuzurKit)
- **RC-FR-001** İstemci yalnızca `URLSession` kullanır; üçüncü parti bağımlılık yoktur (Anayasa VI). Taban adres yalnızca derleme ayarıdır (xcconfig → `Info.plist` anahtarı); sözleşme §7.1'deki `API_BASE_URL` iOS'ta bu anahtardır, sunucu ortam değişkeni değildir. Koda ya da spec'e host yazılmaz.
- **RC-FR-002** İstekler anonimdir: çerez, kimlik, konum, şehir, cihaz modeli, dil ya da sorgu parametresi içermez. `URLSessionConfiguration.ephemeral` tabanlı, `httpCookieStorage = nil`, `urlCache` istemcinin kendi önbelleğidir. User-Agent varsayılan sistem değeridir; ek başlık yalnızca `If-None-Match`.
- **RC-FR-003** Önce manifest indirilir. Önbellekte manifest varsa onun `ETag`'i `If-None-Match` ile gönderilir; `304` yanıtında paketler indirilmez ve önbellek "denetlendi" olarak işaretlenir.
- **RC-FR-004** İstek zaman aşımı kısadır: manifest 10 sn, paket başına 15 sn, tüm yenileme turu 30 sn. Aşılırsa tur iptal edilir ve etkin değerler değişmez.
- **RC-FR-005** Manifest imzası Ed25519 ile CryptoKit `Curve25519.Signing.PublicKey.isValidSignature(_:for:)` kullanılarak doğrulanır. İmzalanan veri: manifest JSON'undan `signature` alanı çıkarıldıktan sonra RFC 8785 (JCS) kanonik biçimindeki UTF-8 bayt dizisidir. `keyId` de imzalanan veriye dahildir. `signature` standart base64 (dolgulu, RFC 4648 §4) olarak çözülür; çözülemeyen ya da 64 bayt olmayan değer manifest'i reddeder (RC-FR-073).
- **RC-FR-006** Uygulamada en fazla 2 gömülü açık anahtar bulunur (`keyId → raw 32 bayt`). Manifest'in `keyId`'si bu listede yoksa ya da imza geçersizse manifest tümüyle reddedilir; önbellekteki önceki manifest ve paketler değişmeden kalır. Anahtar rotasyon sırası (sözleşme §7.2): (1) yeni açık anahtar bir uygulama sürümüne gömülüp mağazaya çıkar; (2) yeterli benimsemeden sonra sunucuda `SIGNING_PRIVATE_KEY` ve `SIGNING_KEY_ID` değiştirilir; (3) eski açık anahtar sonraki uygulama sürümünde kaldırılır. Sunucu yeni `keyId` ile imzalamaya ancak (1) tamamlandıktan sonra başlar.
- **RC-FR-007** `schema` alanı desteklenen sürümden büyükse manifest reddedilir. Uygulama `schema: 1` okur (sözleşme §6).
- **RC-FR-008** Manifest'teki bir `kind` sürümü önbellektekinden büyükse paket indirilir; yalnızca değişen `kind`'lar indirilir. İndirilen baytların SHA-256'sı (CryptoKit `SHA256`) manifest'teki değerle birebir eşleşmezse paket reddedilir. Karşılaştırma küçük harf hex (64 karakter) ile yapılır; biçimi geçersiz `sha256` o girişi reddeder (RC-FR-073).
- **RC-FR-009** Paketin `minAppVersion`'ı uygulamanın `CFBundleShortVersionString`'inden büyükse (semver karşılaştırması, eksik bileşen 0) paket yok sayılır; o `kind` için önceki önbellek, o da yoksa gömülü varsayılan kullanılır.
- **RC-FR-010** Geri yürütme koruması (sözleşme §7.2): her `kind`'ın `version`'ı tek yönlü artar. Manifest'teki bir `kind` sürümü önbellektekinden **düşükse**, imza geçerli olsa bile o paket reddedilir; önbellek ve etkin değer değişmez. Aynı sürüm numarasıyla farklı `sha256` gelirse paket reddedilir ve kayıt düşülür (paketler değişmezdir; sürüm yeniden kullanılmaz). Geri alma sunucuda yeni bir sürüm numarasıyla yapılır; istemci bunu normal ileri sürüm olarak kabul eder. Test: RC-AC-14.
- **RC-FR-011** Şeması çözülemeyen (bozuk JSON, eksik zorunlu alan, tip uyuşmazlığı) paket reddedilir. Bilinmeyen ek alanlar yok sayılır (ileri uyumluluk).
- **RC-FR-012** Bir `kind`'ın reddedilmesi diğerlerini etkilemez; her `kind` bağımsız olarak kabul edilir ya da reddedilir. Manifest reddedilirse hiçbir `kind` güncellenmez.
- **RC-FR-013** Paketlerde `reviewed` alanı taşıyan her öğe için istemci yeniden süzer: `reviewed != true` olan öğe, sunucu göndermiş olsa bile kullanılmaz (Anayasa III; savunma derinliği).

### Önbellek ve geri dönüş
- **RC-FR-020** Doğrulanmış manifest ve paketler App Group kapsayıcısında (`group.com.huzur.app`, `RemoteConfig/` alt dizini) saklanır; widget ve Live Activity eklentileri aynı önbelleği salt okunur kullanır.
- **RC-FR-021** Yazma atomiktir: önce geçici dosyaya yazılır, doğrulanır, sonra `replaceItemAt` ile yerine konur. Manifest, ona bağlı tüm paketler yerleştikten sonra en son yazılır; yarım tur önbelleği tutarsız bırakmaz.
- **RC-FR-022** Önbellekten okurken de SHA-256 tekrar doğrulanır; tutarsız dosya silinir ve o `kind` için gömülü varsayılana düşülür.
- **RC-FR-023** Etkin değer önceliği: geçerli önbellek → gömülü varsayılan. Her `kind` için uygulama paketinde bir gömülü varsayılan bulunur (Anayasa II). Önbellek süresiz geçerlidir; ağ yokluğu önbelleği geçersiz kılmaz.
- **RC-FR-024** Vakit hesabı (`PrayerTimeCalculator`) ve bildirim planlaması (`NotificationPlanner`) `RemoteConfigClient`'ı çağırmaz ve onu beklemez. Yalnızca o an elde mevcut etkin değerleri (ör. şehir koordinat düzeltmesi) senkron olarak okur.
- **RC-FR-025** Yeni etkin değer gelince istemci bir değişiklik bildirimi yayar; uygulama ilgili yüzeyleri (ana ekran, widget zaman çizelgesi, gerekiyorsa bildirim yeniden planı) yeniler.

### Paket bazlı entegrasyon
- **RC-FR-030 config** `flags` (`ramadanMode`, `liveActivity`, `qibla`, `metrics`) özellikleri açıp kapatır. Bayrak yalnızca var olan, gömülü olarak da kapatılabilen bir özelliği gizler; yeni davranış getirmez. Bilinmeyen bayrak yok sayılır; eksik bayrak gömülü varsayılanı alır.
- **RC-FR-031 config** `minSupportedAppVersion` uygulama sürümünden büyükse ana ekranda kapatılabilir, tek satırlık bir güncelleme notu gösterilir (`updateMessage` varsa onun metni, yoksa yerel nötr metin; `url` yalnızca `https://apps.apple.com/` ile başlıyorsa açılır). Uygulama hiçbir koşulda kilitlenmez ya da işlevini kısıtlamaz.
- **RC-FR-032 content** Uzak `items` gömülü `content_tr.json` havuzuyla `id` üzerinden birleştirilir: aynı `id` uzaktaki sürümle değiştirilir, yeni `id`'ler eklenir. Yalnızca `reviewed: true` ve künyesi (`reference`, `source`) dolu öğeler alınır. Uzak paket öğe silemez; silme için bir sonraki uygulama sürümü gerekir (Açık soru 4). `DailyContentSelector` birleşik havuz üzerinde çalışır.
- **RC-FR-033 ramadan** Uzak `years` kayıtları, aynı `hijriYear` için gömülü `ramadan_tr.json` kaydının yerine geçer (spec 004, RM-FR-002). Yalnızca `reviewed: true` kayıtlar; `start`/`end` `YYYY-MM-DD` takvim tarihleridir (RC-FR-073); `start < end` ve `end − start` takvim farkı 29–30 gün değilse kayıt reddedilir. Kayıt yoksa spec 004'teki tahmin yolu aynen kalır.
- **RC-FR-034 copy** `RamadanCopy` (spec 004, RM-FR-050) ve benzeri onay kapıları için uzak `strings` bir anahtarı yalnızca `reviewed: true` ise açar. Uzak metin gömülü onaylı metnin yerine geçebilir; gömülü onaysız anahtar uzaktan onay alırsa açılır. Uzak paket bir anahtarı kapatamaz, yalnızca açar ya da metni değiştirir (Açık soru 5). Uygulamada tanımlı olmayan anahtar yok sayılır.
- **RC-FR-035 announcements** `startsAt ≤ şimdi < endsAt` (RFC 3339, UTC, `Z` ile biter; RC-FR-073), `minAppVersion` uygun ve `reviewed: true` olan ilk öğe ana ekranda tek satır, en fazla 2 satıra sarılan metin olarak gösterilir. Kullanıcı kapatabilir; kapatılan `id` App Group'ta saklanır ve tekrar gösterilmez. Metin düz metindir (Markdown/bağlantı yok). Bildirim olarak gönderilmez.
- **RC-FR-036 cities** `overrides` plaka koduna göre `TurkishCities` koordinatlarını değiştirir. Doğrulama: plaka 1–81, enlem 35.5–42.5, boylam 25.5–45.0, rakım −50…5000 m; aralık dışı kayıt reddedilir. Düzeltme, o şehri seçmiş kullanıcının `SavedLocation`'ına da uygulanır (yalnızca kaynak `city` ise; cihaz konumu değişmez) ve bildirim planı yeniden hesaplanır.
- **RC-FR-037 audio** Ses v1'de hiçbir pakete bağlı değildir (sözleşme §7.5); `audio/{sha256}.m4a` desteği bu spec'in kapsamı dışındadır. Bağlama v1.2'de `config.audio` alanıyla gelir ve ayrı bir spec'te (#21, #22) ele alınır. İstemci manifest'te tanımadığı `kind`'ı yok sayar.

### Anonim metrik (`MetricsClient`, HuzurKit)
- **RC-FR-050** Sayaçlar yalnızca sabit bir izin listesinden gelir: `app_open`, `notif_permission_on`, `ramadan_mode_on`, `widget_installed`, `qibla_open` (sözleşme §4). Listede olmayan anahtar derleme zamanında tanımlanamaz (enum).
- **RC-FR-051** Sayaçlar yerel güne göre (kullanıcının takvimi) App Group'ta tutulur. Değerler 0–1000 aralığına kırpılır. Durum sayaçları (`notif_permission_on`, `ramadan_mode_on`, `widget_installed`) 0/1 değerlidir ve günün son durumunu yansıtır.
- **RC-FR-052** Gönderim günde en fazla bir kez yapılır ve yalnızca tamamlanmış (önceki) günlerin sayaçlarını içerir. Gövde: `day`, `appVersion`, `osMajor`, `counters` (sözleşme §4). `day`, cihazın yerel takvim günüdür (`YYYY-MM-DD`; RC-FR-073). Başka alan, başlık ya da tanımlayıcı eklenmez. Zaman bilgisi gün hassasiyetindedir.
- **RC-FR-053** Gönderilemeyen günler, yerel takvime göre bugünden 7 günden eskiyse istemci tarafından atılır; bu, sunucunun kabul ettiği `[bugün-7, bugün]` penceresiyle uyumludur (sözleşme §7.6). Her gün ayrı istekle ve ayrı turda gönderilir (tur başına en fazla 1 istek). `204` yanıtında (kabul ya da sunucu penceresi dışı sessiz atma) gün silinir; `4xx` yanıtta o gün silinir; `5xx` ve ağ hatasında gün saklanmaya devam eder.
- **RC-FR-054** Ayarlar'da "Anonim kullanım istatistiği" anahtarı bulunur; açıklama metni neyin gönderildiğini ve neyin gönderilmediğini sade dille yazar. Kapatılınca bekleyen tüm sayaçlar silinir ve sayım durur. Varsayılan değer Açık soru 1'e bağlıdır.
- **RC-FR-055** Etkin `config.flags.metrics == false` ise hiçbir sayaç gönderilmez (sayım da yapılmaz); gömülü varsayılan `config`'te bu bayrağın değeri Açık soru 1 ile birlikte karara bağlanır.
- **RC-FR-056** Metrik ucu `{API_BASE_URL}/public/v1/metrics` biçimindedir (sözleşme §4); `API_BASE_URL` yalnızca xcconfig → `Info.plist` anahtarıdır (RC-FR-001). Metrik istemcisi `RemoteConfigClient` ile aynı anonim oturum kurallarını (RC-FR-002) uygular.

### Çalışma zamanı ve bütçe
- **RC-FR-060** Yenileme iki noktada tetiklenir: (a) uygulama ön plana geldiğinde, son başarılı denetimden en az 6 saat geçmişse; (b) mevcut `BackgroundRefresh` (`com.huzur.app.refresh`) görevinde, bildirim yeniden planlamasından **sonra** ve ondan bağımsız. Metrik gönderimi aynı noktalarda, yenileme turundan sonra denenir.
- **RC-FR-061** Arka plan görevinin süresi dolarsa (`expirationHandler`) uzak tur iptal edilir; bildirim yeniden planlaması önce bittiği için etkilenmez.
- **RC-FR-062** Düşük Güç Modu açıkken ya da ağ Düşük Veri Modu'ndayken (`NWPath.isConstrained`; hücresel/pahalı ağ tek başına kısıt sayılmaz) yalnızca manifest denetlenir, paketler bir sonraki uygun tura bırakılır; metrik gönderilmez. `allowsConstrainedNetworkAccess = false` paket istekleri için kullanılır.
- **RC-FR-063** Tek bir tur aynı anda yalnızca bir kez çalışır (aktör); eşzamanlı tetikler aynı turu bekler.
- **RC-FR-064** Ardışık başarısızlıklarda bir sonraki ön plan denemesi üstel geri çekilmeyle ertelenir (6 sa → 12 sa → 24 sa üst sınır).

### Gizlilik
- **RC-FR-070** App Privacy etiketi: *Data Not Linked to You* → yalnızca "Usage Data / Product Interaction", izleme yok. Gizlilik politikası metni remote config ve anonim metriği anlatacak şekilde güncellenir (#26).
- **RC-FR-071** Gizlilik ve Ayarlar ekranındaki açıklama, gönderilen sayaç anahtarlarının tam listesini gösterir.
- **RC-FR-072** Kod taramasında `RemoteConfigClient` ve `MetricsClient` dışında `URLSession` kullanımı bulunmaz (Anayasa I).
- **RC-FR-073 biçimler (sözleşme §7.1)** `sha256` küçük harf hex, 64 karakter. `signature` standart base64, dolgulu. Takvim tarihleri (`start`, `end`, `date`, metrik `day`) `YYYY-MM-DD` biçimindedir; içerik tarihleri Türkiye yerel takvim gününü ifade eder. Zaman damgaları (`publishedAt`, `startsAt`, `endsAt`, `reviewedAt`) UTC RFC 3339 biçimindedir ve `Z` ile biter; `Z` ile bitmeyen ya da çözülemeyen değer o kaydı geçersiz kılar (RC-FR-011 kapsamında).

## İşlevsel olmayan gereksinimler
- **RC-NFR-001** Soğuk açılış etkin değerleri ağa gitmeden ≤ 50 ms içinde (önbellekten ya da gömülü varsayılandan) sağlar; ilk ekran ağ yanıtını beklemez.
- **RC-NFR-002** Tipik bir yenileme turu (manifest `304`) ≤ 2 KB veri aktarır; tüm paketlerin tam indirilmesi ≤ 500 KB'dır (ses hariç).
- **RC-NFR-003** Widget eklentisi ağ isteği yapmaz; yalnızca App Group önbelleğini okur.
- **RC-NFR-004** İstemciler Swift 6 katı eşzamanlılıkla derlenir; durum aktör içinde tutulur.
- **RC-NFR-005** Hiçbir doğrulama hatası kullanıcıya hata olarak gösterilmez; yalnızca `os.Logger` (gizli, `.private` alanlarla) kaydı düşülür.
- **RC-NFR-006** Testler Swift Testing ile yazılır, ağa çıkmaz; sahte `URLProtocol` alt sınıfı ve test anahtar çiftiyle (yalnızca test hedefinde, üretim anahtarlarından ayrı) çalışır.

## Kabul kriterleri
- **RC-AC-1 (RC-FR-005, 006)** Test anahtarıyla imzalı manifest kabul edilir; tek bayt değiştirilmiş manifest, bilinmeyen `keyId`, eksik `signature` reddedilir. İkinci gömülü anahtarla imzalı manifest de kabul edilir.
- **RC-AC-2 (RC-FR-005)** RFC 8785 kanonikleştirme: anahtar sırası farklı ve boşluklu iki eşdeğer JSON aynı bayt dizisini üretir; sayılar, Unicode kaçışları ve iç içe nesneler için RFC 8785 ek örnekleri geçer.
- **RC-AC-3 (RC-FR-008, 011, 012)** SHA-256 uyuşmayan `content` paketi reddedilir, aynı turdaki geçerli `cities` paketi kabul edilir. Bozuk JSON ve eksik alanlı paket reddedilir; önbellekteki önceki sürüm etkin kalır.
- **RC-AC-4 (RC-FR-009)** `minAppVersion: "9.0.0"` olan paket 1.0.0 uygulamada yok sayılır; `1.0` ve `1.0.0` eşit kabul edilir.
- **RC-AC-5 (RC-FR-003)** Önbellekte ETag varken `304` dönen sahte sunucuda paket isteği yapılmaz.
- **RC-AC-6 (RC-FR-020…023)** Çevrimdışı (`URLError.notConnectedToInternet`): önbellek varsa onun değerleri, yoksa gömülü varsayılanlar döner; önbellek silinmez. Önbellekte bozulmuş dosya → gömülü varsayılan.
- **RC-AC-7 (RC-FR-024)** `NotificationPlanner` ve `PrayerTimeCalculator` testleri `RemoteConfigClient` olmadan çalışır; HuzurKit'te bu iki modülden istemciye bağımlılık yoktur (derleme bağımlılık taraması).
- **RC-AC-8 (RC-FR-032, 013)** Birleşik içerik havuzu: uzak `reviewed: false` öğe yok sayılır; aynı `id` uzak sürümle değişir; seçici aynı tarih için deterministik kalır.
- **RC-AC-9 (RC-FR-033, 034)** Uzak onaylı Ramazan kaydı gömülü kaydın yerine geçer; geçersiz süreli kayıt reddedilir. Gömülü onaysız `RamadanCopy` anahtarı uzak `reviewed: true` ile açılır, uzak `reviewed: false` ile açılmaz.
- **RC-AC-10 (RC-FR-036)** Plaka 34 düzeltmesi uygulanır; enlemi 60 olan kayıt reddedilir; seçili şehir 34 ise bildirim planı yeniden hesaplanır.
- **RC-AC-11 (RC-FR-050…055)** Metrik: izin listesi dışı anahtar yok; aynı gün ikinci gönderim yapılmaz; Ayarlar kapalıyken ya da `flags.metrics == false` iken sahte sunucuya hiç istek gitmez; gövdede yalnızca dört üst alan bulunur; 1500 değeri 1000'e kırpılır.
- **RC-AC-12 (RC-FR-062, 063)** Düşük Veri Modu simülasyonunda paket isteği yapılmaz; iki eşzamanlı `refresh()` tek manifest isteği üretir.
- **RC-AC-13** `swift test` yeşil; `xcodebuild` (App + Widgets) BUILD SUCCEEDED; kod taramasında yeni üçüncü parti bağımlılık yok ve `URLSession` yalnızca iki istemcide.
- **RC-AC-14 (RC-FR-010, sözleşme §7.2)** Geri yürütme koruması: önbellekte `content` `version: 5` iken imzalı manifest `version: 4` getirirse paket indirilmez, reddedilir, önbellekteki v5 etkin kalır. Sunucu rollback'i yeni sürüm numarasıyla (`version: 6`, içerik v4) yayınlarsa paket kabul edilir. Aynı `version: 5` ile farklı `sha256` gelirse paket reddedilir.
- **RC-AC-15 (RC-FR-073, sözleşme §7.1)** Biçim testleri: büyük harf ya da 64 karakter olmayan `sha256` reddedilir; dolgusuz base64 `signature` reddedilir; `YYYY-MM-DD` dışındaki `start`/`end` (ör. `2027-2-8`) reddedilir; `Z`'siz `startsAt` reddedilir; metrik `day` aynı biçimde gönderilir.

## Kapsam dışı
Ses dosyaları (`audio`) ve indirilmesi; push bildirimleri; A/B testi ve kullanıcı segmentasyonu; sunucu tarafı (yayın hattı, imzalama, metrik toplama — `huzur-admin-api`); admin paneli; çökme raporlama.

## Açık sorular
1. **Metrik varsayılanı:** "Anonim kullanım istatistiği" anahtarı ilk kurulumda **açık** mı **kapalı** mı gelmeli? Açık: anayasa I ve sözleşme izin veriyor, veri tamamen toplu; ancak "takipsiz" vaadiyle algı riski. Kapalı: güven mesajıyla tam uyumlu, ama örneklem çok küçük kalır. Onboarding'de tek satırlık bir seçim de seçenek. Gömülü `config.flags.metrics` değeri de bununla birlikte belirlenir.
2. **Mevcut kullanıcılar:** Metrik varsayılanı "açık" olursa, güncellemeyle gelen mevcut kullanıcılara bir kerelik bilgi notu gösterilmeli mi?
3. **Anahtar rotasyonu takvimi:** İkinci gömülü anahtar ilk sürümde mi gelsin (yedek, yalnızca açık anahtar) yoksa ilk rotasyonda mı? Öneri: ilk sürümde 2 anahtar. (Sözleşme v1.1 §7.2 rotasyon sırasını belirledi, bkz. RC-FR-006; ikinci anahtarın ilk sürümde gömülüp gömülmeyeceği hâlâ açık karardır.)
4. **İçerik silme:** Uzak paket gömülü bir öğeyi geri çekebilmeli mi (ör. sonradan zayıf bulunan bir rivayet, Anayasa III)? Öneri: `content` paketine `revokedIds` alanı eklemek — sözleşme değişikliği gerektirir (`docs/platform/contract.md` önce). (Sözleşme v1.1 §7 bu konuyu kapsamaz; `revokedIds` sözleşmede yoktur, soru açık.)
5. **Copy kapısının kapatılması:** Uzak `copy` paketi onaylı bir metni geri çekebilmeli mi? Bu da sözleşmede `reviewed: false` anlamının "kapat" olarak tanımlanmasını gerektirir.
6. **Yenileme aralığı:** Ön plan yenileme eşiği 6 saat makul mü, yoksa manifest `max-age=300` ile uyumlu daha kısa bir aralık mı (ör. 1 saat) istenir?
7. **Duyuru kapsamı:** Duyurular bayraklarla (ör. yalnızca Ramazan modunda) hedeflenebilmeli mi? Şu an hedefleme yok; yalnızca tarih ve sürüm.
8. **Gizlilik metni sahipliği:** Gizlilik politikası metninin barındırıldığı yer ve hukuki gözden geçirme #26 kapsamında mı, ayrı bir issue mu?
