# App Review yanıtı: Guideline 2.1 Information Needed (2026-12-11)

Bu metin hem App Store Connect'teki ret mesajına **yanıt** olarak, hem de **App Review Information → Notes** alanına yapıştırılır. `[...]` ile işaretli yerleri gönderimden önce doldurun.

---

Hello, and thank you for the review. Below is the requested information. The screen recording is attached to this reply.

**1. Screen recording**
The attached video was recorded on a physical iPhone [model] running iOS [version]. It starts by launching the app from the Home Screen and shows the typical flow: first launch and permission prompts (location, notifications), today's prayer times and countdown, the expanded daily times, the Explore tab (daily verse/hadith, religious days calendar, greeting cards), the dhikr counter, the Qibla compass, Settings, and the Home Screen widget.
The app has **no account registration or login**, **no user-generated content**, and **no paid content or In-App Purchases**, so those flows do not exist.

**2. Purpose and target audience**
Vakit is a prayer times app for Muslims in Turkey (Turkish-speaking users). It shows the five daily prayer times for the user's location, sends a notification (optionally with an adhan sound) when each prayer time begins, and shows a countdown to the next prayer. It also includes a Qibla compass, a dhikr counter, a Ramadan schedule (imsakiye), a calendar of religious days, a daily verse and hadith, and greeting cards for religious holidays. It solves the daily need of knowing exactly when to pray, without ads or accounts: prayer times are calculated on the device and the user's location never leaves the device.

**3. Setup and access**
No login, credentials or sample files are needed. On first launch, allow location access (or pick a city manually) and optionally allow notifications. All features are then available from the tabs: Prayer Times, Explore, Dhikr, Qibla and Settings. The widget can be added from the Home Screen widget gallery.

**4. External services**
- Our own content server (`api.huzur.cloudkit.com.tr` / `cdn.huzur.cloudkit.com.tr`), operated by us. The app downloads signed content packages from it (verses, hadiths, religious days, greeting cards, adhan audio, calculation settings) and verifies their signatures on the device.
- Anonymous usage counters (e.g. how many times the app was opened per day) are sent once a day to the same server, with no identifiers, location or IP stored. Users can turn this off in Settings.
- Session recording: our Session Replay SDK sends screen images, touch positions, device model, iOS version and time zone to `replay-collector.cloudkit.com.tr`. It is on by default and can be turned off in Settings → Gizlilik → Kullanım istatistiği → Uygulama iyileştirme verileri. The city name and typed text are covered on the device before sending; prayer, missed-prayer and dhikr screens are visible in the images. Feedback and survey answers are sent only when the user submits them.
- Khatm groups (optional): people can share the 30 parts of the Quran with a group. Only after explicit consent, a nickname and the parts the person takes are stored on our server and shown to group members. No account, email or phone number is used; membership is a random key kept in the Keychain. Groups can be left, deleted and reported in the app, and names are filtered on the server.
- Apple frameworks: Core Location (on-device; the city name comes from a built-in table, no geocoding service), Core Motion/heading for the Qibla, UserNotifications and WidgetKit.
Apart from the Session Replay SDK there are no other SDKs. There are no ads, no authentication, payment or AI services.

**5. Regional differences**
The app works the same way in all regions where it is offered. Its content and interface are in Turkish, and prayer times use the calculation method of Turkey's Presidency of Religious Affairs (Diyanet), so it is designed mainly for users in Turkey. [Konum Türkiye dışındaysa ne olduğunu doğrulayın ve buraya yazın: ör. "Outside Turkey, times are still calculated from the device's coordinates."]

**6. Regulated industry / third-party material**
The app is not in a regulated industry. Quran translations are from the Elmalılı Hamdi Yazır translation, which is in the public domain. Hadiths are cited with their classical sources. [Ezan ses kaydının kaynağını/lisansını yazın, ör. "The adhan recordings are our own / licensed from …".]

**7. In-App Purchases**
None. The app is completely free and has no In-App Purchases or subscriptions.
