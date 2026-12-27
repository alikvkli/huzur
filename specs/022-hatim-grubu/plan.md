# Plan 022: Hatim grubu

Sıra: anayasa ve sözleşme → API → iOS → panel. API ve iOS, sözleşme birleştikten sonra paralel yürüyebilir.

Anayasa I ve VI değişikliği ile sözleşme §11 (`docs/platform/contract.md`) 2026-12-27'de işlendi. API ayrıntısı yalnızca sözleşmede durur.

## Backend (`huzur-admin-api`)
- Yeni paket `hatim`, yeni Flyway geçişi: `hatim_groups`, `hatim_members` (anahtar özeti), `hatim_juz` (`group_id, juz` birincil anahtar), `hatim_reports`.
- Cüz alma tek işlemde koşullu güncellemedir (`WHERE member_id IS NULL`); etkilenen satır eksikse işlem geri alınır. Grup sürümü aynı işlemde artar.
- Anahtarı istemci üretir; sunucuda SHA-256 özeti saklanır. Kod `SecureRandom` ile üretilir ve tekil indekslidir.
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
- **Canlı bağlantı** (#250): `HatimGroupModel.watch` bağlantıyı ve yoklamayı birlikte yürütür; bağlantı açıkken yoklama iki dakikaya iner.
- **Ramazan yoğunluğu**: 30 saniyelik yoklama `304` ile karşılanır; yük testi yayından önce yapılır.
- **Kötüye kullanım**: bir üye bütün cüzleri alabilir. Kurucu okunmamışları boşa çıkarır ya da üyeyi çıkarır.
