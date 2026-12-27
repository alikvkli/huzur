# Plan 022: Hatim grubu

Sıra: anayasa ve sözleşme → API → iOS → panel. API ve iOS, sözleşme birleştikten sonra paralel yürüyebilir. Anayasa ve sözleşme metinleri aşağıda **öneridir**; spec onaylanınca HG-T01 ve HG-T02 ile işlenir.

## Anayasa değişikliği önerisi
- **I, "Kişisel ibadet kaydı cihazda kalır"** maddesine: "Tek istisna hatim grubudur (spec 022): kullanıcı açık rızayla katıldığı grupta takma adını, aldığı cüzleri ve okundu işaretlerini sunucuyla paylaşır. Kişisel hatim bu istisnaya girmez."
- **I, tanımlayıcı** maddesine: "Hatim grubunda her grup için ayrı, rastgele üye anahtarı üretilir; cihazı ya da kişiyi gruplar arasında tanımlamaz."
- **I, ağ kullanımı**: "üç biçimde" → "dört biçimde"; 4. madde: "**Hatim grubu (spec 022):** Yalnızca bir gruba katılan ya da grup kuran kullanıcıda çalışır."
- **I, App Privacy etiketi**: "User Content / Other User Content" ve "Identifiers / User ID" eklenir. Kullanıcıya bağlı sayılıp sayılmayacağı yayından önce Apple tanımlarıyla denetlenir; şüphede "Linked to You" seçilir.
- **VI, "Topluluk eklenmez"**: "Davetle katılınan hatim grubu bu sınırın dışındadır; sohbet, sıralama ve herkese açık grup eklenmez."

## Sözleşme önerisi (`docs/platform/contract.md` §11, v1.5)
Kök: `{API_BASE_URL}/public/v1/hatim-groups`. Kurma, önizleme ve katılma dışındaki istekler `Authorization: Bearer <üye anahtarı>` taşır.

| Uç | Kim | İş |
|---|---|---|
| `POST /` | herkes | Grup kurar; üye anahtarını bir kez döner |
| `POST /preview` `{code}` | herkes | Ad, süre, üye sayısı |
| `POST /join` `{code, nickname}` | herkes | Üye anahtarını bir kez döner |
| `GET /{id}` | üye | Bütün grup durumu; `ETag` ve `304` |
| `POST /{id}/claims` `{round, juz: [..], memberId?}` | üye; `memberId` yalnızca kurucu | Boş cüzleri alır ya da verir; hepsi ya da hiçbiri |
| `PUT /{id}/juz/{n}` `{round, memberId}` | kurucu | Okunmamış cüzü aktarır |
| `DELETE /{id}/juz/{n}?round=` | sahibi ya da kurucu | Okunmamış cüzü boşa çıkarır |
| `PUT` · `DELETE /{id}/juz/{n}/read?round=` | yalnızca sahibi | Okundu işareti; tekrarı zararsız |
| `POST /{id}/rounds` `{fromRound, term}` | kurucu | Yeni tur |
| `PATCH /{id}` | kurucu | Ad, süre |
| `POST /{id}/code` | kurucu | Kodu yeniler |
| `PATCH` · `DELETE /{id}/members/me` | üye | Takma ad; ayrılma |
| `DELETE /{id}/members/{memberId}` | kurucu | Üyeyi çıkarır, kodu yeniler |
| `PUT /{id}/founder` `{memberId}` | kurucu | Devreder |
| `POST /{id}/report` | üye | Grubu bildirir |
| `DELETE /{id}` | kurucu | Grubu siler |

- Kod önizleme ve katılmada adreste değil gövdededir; erişim loglarına düşmez.
- Her değişiklik yeni grup durumunu döner. `round` eskiyse `409 stale-round`; dolu cüzde `409 juz-taken` ve sahibinin `memberId`'si.
- Bilinmeyen grup ve geçersiz anahtar aynı `404` yanıtını alır.
- Ramazan turunda sunucu yalnızca hicri yılı tutar; günleri istemci kendi takviminden okur.
- `config.flags.hatimGroups`: eksik ya da `false` iken istemci özelliği gizler.
- Panel: `GET /admin/v1/hatim-group-reports`, `DELETE /admin/v1/hatim-groups/{id}`.

## Backend (`huzur-admin-api`)
- Yeni paket `hatim`, yeni Flyway geçişi: `hatim_groups`, `hatim_members` (anahtar özeti), `hatim_juz` (`group_id, juz` birincil anahtar), `hatim_reports`.
- Cüz alma tek işlemde koşullu güncellemedir (`WHERE member_id IS NULL`); etkilenen satır eksikse işlem geri alınır. Grup sürümü aynı işlemde artar.
- Anahtar 256 bit rastgele, `SecureRandom`; SHA-256 özeti saklanır. Kod da `SecureRandom` ile üretilir ve tekil indekslidir.
- Hız sınırı mevcut `IpHasher` ve Redis düzeniyle. Mobil operatörlerde çok kişi aynı IP'yi paylaşır; sınır başarısız kod denemesine sıkı, başarılı katılmaya gevşektir.
- Günlük temizlik işi HG-FR-043'ü uygular. Veritabanı yedeklerinin saklama süresi öğrenilip gizlilik metnine yazılır.
- `SecurityConfig` yeni kökü açar; yönetici JWT'si bu uçlarda, üye anahtarı yönetici uçlarında geçmez.

## iOS
- **VakitKit `HatimGroup/`**: `HatimGroupState` (sunucu modeli), `HatimGroupClient` (URLSession, sahte taşıyıcıyla test), `HatimGroupCache` (App Group), `PendingReads` (çevrimdışı kuyruk), `HatimGroupReminders` (spec 020 bütçesine katılır), paylaşım metni.
- **App**: `HatimGroupModel` ayrı `@Observable`; `AppModel` yalnızca hatırlatmaları alır. Ekranlar `Views/HatimGroup/`; Yeni ortak parçalar: 30 parçalı `JuzRing`, boş cüz seçimi, kişi satırı. `JuzGrid` kullanılmaz.
- Üye anahtarı Anahtar Zinciri'nde `AfterFirstUnlock`, eşitleme kapalı. Şifreli yedekle taşınır. Anahtar uygulama silinince kalabildiği için yeniden kurulumda grup geri gelir; gizlilik metni bunu yazar.
- Evrensel bağlantı: `applinks:app.huzur.cloudkit.com.tr`, `site/public/.well-known/apple-app-site-association` ve `/hatim/` sayfası. Sayfa kodu tarayıcıda `#` bölümünden okur.

## Riskler
- **App Store 1.2 (kullanıcı içeriği)**: süzme, bildirme ve kaldırma v1'e bu yüzden girer. Yaş derecelendirme anketi yeniden doldurulur.
- **Kurucu telefonu kaybederse** grup yönetilemez, ama cüz alma ve okuma sürer; değişiklik durunca grup 90 gün sonra silinir.
- **Ramazan yoğunluğu**: 30 saniyelik yoklama `304` ile karşılanır; yük testi yayından önce yapılır.
- **Kötüye kullanım**: bir üye bütün cüzleri alabilir. Kurucu okunmamışları boşa çıkarır ya da üyeyi çıkarır.
