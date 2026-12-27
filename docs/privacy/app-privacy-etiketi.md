# App Store Connect — App Privacy yanıtları

Kaynak: RC-FR-070, `docs/platform/contract.md` §4 ve §7.6. App Store Connect → App Privacy formunu doldururken bu yanıtları kullanın.

## Veri toplanıyor mu?
**Evet.** Anonim kullanım istatistiği ve ekran kaydı (spec 018) varsayılan olarak açıktır; ikisi de Ayarlar'dan kapatılabilir. Hatim grubu (spec 022) yalnızca grup kuran ya da katılan kullanıcıda, açık rızadan sonra veri gönderir.

## Toplanan veri türleri
| Kategori | Tür | Kullanıcıya bağlı mı | İzleme | Amaç |
|---|---|---|---|---|
| Usage Data | Product Interaction | Hayır (Data Not Linked to You) | Hayır | Analytics |
| Usage Data | Other Usage Data (ekran kaydı) | Hayır (Data Not Linked to You) | Hayır | Analytics |
| Diagnostics | Performance Data (kare hızı) | Hayır (Data Not Linked to You) | Hayır | Analytics |
| User Content | Customer Support (gönderilen geri bildirim ve anket yanıtı) | Hayır (Data Not Linked to You) | Hayır | Analytics |
| User Content | Other User Content (grup adı, takma ad, cüzler) | Evet (Data Linked to You) | Hayır | App Functionality |
| Identifiers | User ID (gruba özel üye anahtarı) | Evet (Data Linked to You) | Hayır | App Functionality |

Başka hiçbir tür işaretlenmez. Özellikle:
- **Location**: toplanmıyor. Konum yalnızca cihazda işlenir; Apple'ın tanımına göre cihazdan çıkmayan veri "toplanan" sayılmaz.
- **Device ID**: yok.
- **Crash Data**: yok. Uygulama içinde çökme raporlama SDK'sı yok.
- **Contact Info, Health, Financial, Contacts, Browsing/Search History, Purchases**: yok.
- **Sensitive Info**: dini inanç bilgisini kapsar. Ekran kaydında namaz, kaza ve zikir ekranları örtülmeden gönderildiği için (#232) bu türün işaretlenmesi gerekebilir; yayından önce hukuk görüşüyle kararlaştırılır. Hatim grubu üyeliğinin bu türe girip girmediği hukuk görüşüyle (spec 022, açık soru 1) kararlaştırılır; `hatimGroups` bayrağı ondan önce açılmaz.

## İzleme (Tracking)
**Hayır.** ATT istemi gösterilmez; `NSUserTrackingUsageDescription` yoktur.

## Privacy Manifest (`PrivacyInfo.xcprivacy`) ile tutarlılık
- `NSPrivacyTracking = false`, `NSPrivacyTrackingDomains` boş.
- `NSPrivacyCollectedDataTypes`: `NSPrivacyCollectedDataTypeProductInteraction`, `NSPrivacyCollectedDataTypeOtherUsageData`, `NSPrivacyCollectedDataTypePerformanceData`, `NSPrivacyCollectedDataTypeCustomerSupport`; hepsinde linked=false, tracking=false, purpose=`NSPrivacyCollectedDataTypePurposeAnalytics`.
- Hatim grubu: `NSPrivacyCollectedDataTypeOtherUserContent`, `NSPrivacyCollectedDataTypeUserID`; linked=true, tracking=false, purpose=`NSPrivacyCollectedDataTypePurposeAppFunctionality`.

## Gizlilik politikası adresi
https://app.huzur.cloudkit.com.tr/gizlilik/ — kaynak `site/public/gizlilik/index.html` (Dokploy servisi: `site`). Metin değişirse `docs/privacy/gizlilik-politikasi.md` ile birlikte güncellenir.
