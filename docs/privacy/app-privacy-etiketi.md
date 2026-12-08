# App Store Connect — App Privacy yanıtları

Kaynak: RC-FR-070, `docs/platform/contract.md` §4 ve §7.6. App Store Connect → App Privacy formunu doldururken bu yanıtları kullanın.

## Veri toplanıyor mu?
**Evet** — yalnızca kullanıcı Ayarlar'dan "Anonim kullanım istatistiği"ni açarsa (varsayılan kapalı).

## Toplanan veri türleri
| Kategori | Tür | Kullanıcıya bağlı mı | İzleme | Amaç |
|---|---|---|---|---|
| Usage Data | Product Interaction | Hayır (Data Not Linked to You) | Hayır | Analytics |

Başka hiçbir tür işaretlenmez. Özellikle:
- **Location**: toplanmıyor. Konum yalnızca cihazda işlenir; Apple'ın tanımına göre cihazdan çıkmayan veri "toplanan" sayılmaz.
- **Identifiers** (User ID / Device ID): yok.
- **Diagnostics** (çökme, performans): yok. Uygulama içinde çökme raporlama SDK'sı yok.
- **Contact Info, Health, Financial, Contacts, User Content, Browsing/Search History, Purchases, Sensitive Info**: yok.

## İzleme (Tracking)
**Hayır.** ATT istemi gösterilmez; `NSUserTrackingUsageDescription` yoktur.

## Privacy Manifest (`PrivacyInfo.xcprivacy`) ile tutarlılık
- `NSPrivacyTracking = false`, `NSPrivacyTrackingDomains` boş.
- `NSPrivacyCollectedDataTypes`: `NSPrivacyCollectedDataTypeProductInteraction`, linked=false, tracking=false, purpose=`NSPrivacyCollectedDataTypePurposeAnalytics`.

## Gizlilik politikası adresi
https://app.huzur.cloudkit.com.tr/gizlilik/ — kaynak `site/public/gizlilik/index.html` (Dokploy: Huzur → `site`). Metin değişirse `docs/privacy/gizlilik-politikasi.md` ile birlikte güncellenir.
