import CoreLocation
import VakitKit
import SwiftUI
import UIKit

/// İlk açılış: şehir → vakitler → bildirim izni.
/// Uzak yapılandırma hazır olana kadar şehir adımında düğmeler pasiftir; ayrı bir yükleme ekranı yoktur.
struct OnboardingView: View {
    let model: AppModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL

    @State private var path: [Step] = []
    @State private var showingCityPicker = false
    @State private var isRequestingNotifications = false

    private enum Step: Hashable {
        case notifications
    }

    private var isReady: Bool { model.bootstrap.phase == .ready }

    private var hasFailed: Bool {
        model.bootstrap.phase == .waitingForNetwork || model.bootstrap.phase == .serverError
    }

    /// Kurulumu bitirmiş ama önbelleği olmayan kullanıcı: şehir sorulmaz, yalnızca indirme beklenir.
    private var isRestoring: Bool { !model.needsOnboarding }

    private var showsTimes: Bool { !isRestoring && isReady && model.settings.location != nil }

    var body: some View {
        NavigationStack(path: $path) {
            cityScreen
                .navigationDestination(for: Step.self) { _ in
                    notificationScreen
                }
        }
        .tint(.accentColor)
        .sensoryFeedback(.selection, trigger: path)
        .sheet(isPresented: $showingCityPicker) {
            CityPickerView(cities: model.cityItems, selectedLocationName: model.settings.location?.name) { city in
                model.selectCity(city)
            }
        }
        .task {
            await model.refreshHealthOnly()
        }
    }

    // MARK: - Ortak düzen

    /// Görsel + başlık + açıklama tek blok olarak dikeyde ortalanır; eylemler alt güvenli alanda durur.
    private func page<Hero: View, Extra: View, Actions: View>(
        title: String,
        body bodyText: String,
        @ViewBuilder hero: () -> Hero,
        @ViewBuilder extra: () -> Extra,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        let hero = hero()
        let extra = extra()
        return GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 16)
                    hero
                    VStack(spacing: 12) {
                        Text(title)
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text(bodyText)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 32)
                    extra
                    Spacer(minLength: 16)
                }
                .padding(.horizontal, 32)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                actions()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
            // Büyük yazı boyutunda kaydırılan metin düğmelerin arkasından görünmesin.
            .background(Color(.systemBackground))
        }
        .background(Color(.systemBackground))
    }

    // MARK: - Adım 1: Şehir

    @ViewBuilder
    private var cityScreen: some View {
        Group {
            if showsTimes {
                timesPage
            } else {
                locationPage
            }
        }
        .transition(.opacity)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: showsTimes)
    }

    private var locationPage: some View {
        page(
            title: isRestoring ? PanelText.string("Vakit hazırlanıyor") : PanelText.string("Hangi şehirdesiniz?"),
            body: isRestoring
                ? PanelText.string("Namaz vakitleri ve günlük içerikler indiriliyor. Bu işlem yalnızca ilk açılışta yapılır.")
                : PanelText.string("Namaz vakitleri şehirden şehre değişir. Konumunuzu kullanın ya da şehrinizi listeden seçin.")
        ) {
            CrescentMark(color: .accentColor, size: 88)
        } extra: {
            if isReady, let error = model.locationService.lastErrorMessage {
                note(error)
            }
            if statusScrolls {
                locationStatus
                    .padding(.top, 24)
            }
        } actions: {
            if !statusScrolls {
                locationStatus
                    .padding(.bottom, 8)
            }
            if hasFailed {
                retryActions
            } else if !isRestoring {
                primaryButton(
                    title: PanelText.string("Konumumu kullan"),
                    isLoading: model.locationService.isRequestingLocation
                ) {
                    model.locationService.requestCurrentLocation(forceEmit: true)
                }
                .disabled(!isReady || model.locationService.isRequestingLocation)
                .accessibilityHint(PanelText.string("Cihazınızın konumunu kullanarak vakitleri hesaplar"))

                secondaryButton(title: PanelText.string("Şehri listeden seç")) {
                    showingCityPicker = true
                }
                .disabled(!isReady)
                .accessibilityHint(PanelText.string("Türkiye'nin 81 ilinden birini listeden seçmenizi sağlar"))
            }
        }
    }

    /// Erişilebilirlik boyutlarında uzun metinler alt alanı büyütmesin diye içerikle birlikte kaydırılır;
    /// kısa yükleme satırı düğmelerin yanında kalır.
    private var statusScrolls: Bool {
        dynamicTypeSize.isAccessibilitySize && (isReady || hasFailed)
    }

    /// Düğmelerin üstündeki tek alan: gizlilik notu, yükleme durumu ya da hata. Üst üste durdukları için yükseklik oynamaz.
    private var locationStatus: some View {
        ZStack {
            if hasFailed {
                failureMessage
            } else {
                privacyNote
                    .opacity(isReady ? 1 : 0)
                    .accessibilityHidden(!isReady)
                if !isReady {
                    loadingStatus
                }
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: model.bootstrap.phase)
    }

    private var privacyNote: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .accessibilityHidden(true)
            Text(PanelText.string("Konumunuz yalnızca vakitleri hesaplamak için kullanılır, hiçbir yere gönderilmez."))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
    }

    private var loadingStatus: some View {
        HStack(spacing: 8) {
            ProgressView()
                .accessibilityHidden(true)
            Text("Hazırlanıyor…")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(progressDescription)
        .accessibilityIdentifier("remoteBootstrap.progress")
    }

    private var progressDescription: Text {
        guard let progress = model.bootstrap.progress, progress.total > 0 else { return Text(verbatim: "") }
        return Text("\(progress.total) paketten \(progress.completed) tanesi")
    }

    private var failureMessage: some View {
        let offline = model.bootstrap.phase == .waitingForNetwork
        let title: LocalizedStringKey = offline ? "İnternete bağlanın" : "İndirme tamamlanamadı"
        let message: LocalizedStringKey = offline
            ? "İlk kurulum için internet gerekiyor. Sonrasında Vakit’i çevrimdışı da kullanabilirsiniz."
            : "İlk kurulum için gereken içeriklere şu anda ulaşılamıyor."
        return VStack(spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .accessibilityIdentifier("remoteBootstrap.title")
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var retryActions: some View {
        let offline = model.bootstrap.phase == .waitingForNetwork
        primaryButton(
            title: offline ? PanelText.string("Tekrar dene") : PanelText.string("Şimdi tekrar dene"),
            action: model.retryBootstrap
        )
        .accessibilityIdentifier("remoteBootstrap.retry")

        Group {
            if offline {
                Text("Bağlanınca indirme kendiliğinden devam eder.")
            } else if let retryDate = model.bootstrap.nextRetryDate {
                countdown(to: retryDate)
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(minHeight: 44)
    }

    private func countdown(to retryDate: Date) -> some View {
        let startedAt = retryDate.addingTimeInterval(-TimeInterval(model.bootstrap.retryDelay))
        return TimelineView(.periodic(from: startedAt, by: 1)) { context in
            let seconds = max(0, Int(ceil(retryDate.timeIntervalSince(context.date))))
            if seconds == 0 {
                Text("Yeniden deneniyor…")
            } else {
                Text("\(seconds) saniye sonra tekrar denenecek")
            }
        }
        .monospacedDigit()
        .accessibilityIdentifier("remoteBootstrap.countdown")
    }

    // MARK: - Adım 1: Vakitler hazır

    private var timesPage: some View {
        let entries = timeEntries
        let nextIndex = entries.firstIndex { $0.prayer == model.nextPrayer?.prayer && $0.date == model.nextPrayer?.date }
        return page(
            title: PanelText.string("Vakitleriniz hazır"),
            body: PanelText.string("Bugünün namaz vakitleri şehrinize göre hesaplandı.")
        ) {
            DayArcView(positions: arcPositions(entries), nextIndex: nextIndex, reduceMotion: reduceMotion)
        } extra: {
            timesCard(entries, nextIndex: nextIndex)
                .padding(.top, 24)
            if let error = model.locationService.lastErrorMessage {
                note(error)
            }
        } actions: {
            primaryButton(title: PanelText.string("Devam et")) { path.append(.notifications) }
        }
    }

    private var timeEntries: [(prayer: Prayer, date: Date?)] {
        if let times = model.todayTimes {
            return times.ordered.map { (prayer: $0.prayer, date: $0.date) }
        }
        return Prayer.allCases.map { (prayer: $0, date: nil) }
    }

    /// İşaretler vakitlerin gerçek aralıklarını izler; saatler henüz yoksa eşit dağılır.
    private func arcPositions(_ entries: [(prayer: Prayer, date: Date?)]) -> [Double] {
        if let first = entries.first?.date, let last = entries.last?.date, last > first {
            let span = last.timeIntervalSince(first)
            return entries.map { ($0.date ?? first).timeIntervalSince(first) / span }
        }
        return entries.indices.map { Double($0) / Double(max(entries.count - 1, 1)) }
    }

    private func timesCard(_ entries: [(prayer: Prayer, date: Date?)], nextIndex: Int?) -> some View {
        VStack(spacing: 0) {
            if let location = model.settings.location {
                cityRow(location.name)
                Divider()
                    .padding(.horizontal, 16)
            }
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: 4) {
                        ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                            timeCell(entry, isNext: index == nextIndex)
                        }
                    }
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                        ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                            timeCell(entry, isNext: index == nextIndex)
                        }
                    }
                }
            }
            .padding(8)
        }
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func cityRow(_ name: String) -> some View {
        Button {
            showingCityPicker = true
        } label: {
            // Erişilebilirlik boyutlarında yan yana sığmazsa alt alta dizilir.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    cityName(name)
                        .fixedSize()
                    Spacer(minLength: 0)
                    changeLabel
                }
                VStack(spacing: 4) {
                    cityName(name)
                    changeLabel
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PanelText.string("Şehir: \(name)", arguments: [.text(name)]))
        .accessibilityHint(PanelText.string("Şehri değiştir"))
    }

    private func cityName(_ name: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "location.fill")
                .font(.footnote)
            Text(name)
                .font(.headline)
        }
    }

    private var changeLabel: some View {
        HStack(spacing: 4) {
            Text(PanelText.string("Değiştir"))
                .font(.subheadline)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(.secondary)
        .fixedSize()
    }

    private func timeCell(_ entry: (prayer: Prayer, date: Date?), isNext: Bool) -> some View {
        let clock = entry.date.map { PrayerTimeFormat.clockString(for: $0, timeZone: model.activeTimeZone) }
        return VStack(spacing: 2) {
            Text(entry.prayer.displayName)
                .font(.footnote.weight(isNext ? .semibold : .regular))
                .foregroundStyle(isNext ? .primary : .secondary)
            Text(clock ?? "--:--")
                .font(.title3.weight(isNext ? .bold : .regular).monospacedDigit())
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background {
            if isNext {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.tertiarySystemFill))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenTime(entry.prayer, clock: clock))
        .accessibilityValue(isNext ? PanelText.string("Sıradaki vakit") : "")
    }

    private func spokenTime(_ prayer: Prayer, clock: String?) -> String {
        if let clock {
            return PanelText.string("\(prayer.displayName) \(clock)", arguments: [.text("\(prayer.displayName)"), .text("\(clock)")])
        }
        return PanelText.string("\(prayer.displayName) henüz hesaplanmadı", arguments: [.text("\(prayer.displayName)")])
    }

    // MARK: - Adım 2: Bildirim

    private var isDenied: Bool {
        model.healthSnapshot.authorizationStatus == .denied
    }

    private var notificationScreen: some View {
        page(
            title: PanelText.string("Vakit girince haber verelim mi?"),
            body: PanelText.string("Her vakit girdiğinde kısa bir bildirim gönderelim. Rahatsız Etmeyin açıkken de ulaşır; istediğiniz zaman kapatabilirsiniz.")
        ) {
            Image(systemName: "bell.badge")
                .font(.system(size: 80, weight: .light))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
        } extra: {
            if isDenied {
                note(PanelText.string("Bildirimler şu an kapalı. Açmak isterseniz telefonunuzun Ayarlar uygulamasından açabilirsiniz."))
            }
        } actions: {
            notificationActions
        }
    }

    @ViewBuilder
    private var notificationActions: some View {
        if model.healthSnapshot.isAuthorized {
            primaryButton(title: PanelText.string("Başla")) { model.completeOnboarding() }
        } else if isDenied {
            primaryButton(title: PanelText.string("Başla")) { model.completeOnboarding() }
            secondaryButton(title: PanelText.string("Ayarlar'ı aç")) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
        } else {
            primaryButton(
                title: PanelText.string("Bildirimlere izin ver"),
                isLoading: isRequestingNotifications
            ) {
                requestNotifications()
            }
            .disabled(isRequestingNotifications)

            secondaryButton(title: PanelText.string("Şimdi değil")) { model.completeOnboarding() }
                .disabled(isRequestingNotifications)
        }
    }

    private func requestNotifications() {
        guard !isRequestingNotifications else { return }
        isRequestingNotifications = true
        Task {
            let granted = await model.requestNotificationPermission()
            await model.refreshHealthOnly()
            isRequestingNotifications = false
            if granted {
                model.completeOnboarding()
            }
        }
    }

    // MARK: - Parçalar

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 16)
    }

    private func primaryButton(
        title: String,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            PrimaryButtonLabel(title: title, isLoading: isLoading)
        }
        .prominentButtonStyle()
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .controlSize(.large)
    }

    private func secondaryButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }
}

/// Vurgu rengi açık görünümde koyu, koyu görünümde açıktır; yazı rengi zeminle ters olmalı.
private struct PrimaryButtonLabel: View {
    let title: String
    let isLoading: Bool

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 8) {
            if isLoading {
                ProgressView()
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(isEnabled ? AnyShapeStyle(Color(.systemBackground)) : AnyShapeStyle(.secondary))
        // `.controlSize(.large)` dolgusuyla birlikte 50 pt yükseklik verir.
        .frame(maxWidth: .infinity, minHeight: 22)
    }
}

private extension View {
    @ViewBuilder
    func prominentButtonStyle() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
    }
}
