import CoreLocation
import HuzurKit
import SwiftUI
import UIKit

struct OnboardingView: View {
    let model: AppModel

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    @State private var step = 1
    @State private var goingBack = false
    @State private var showingCityPicker = false
    @State private var isRequestingNotifications = false

    private let atmosphere = Atmosphere.onboarding
    private let totalSteps = 2

    var body: some View {
        VStack(spacing: 0) {
            topBar

            GeometryReader { proxy in
                ScrollView {
                    stepContent
                        .id(step)
                        .transition(stepTransition)
                        .padding(.horizontal, 24)
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .atmosphereBackground(atmosphere)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            actionBar
        }
        .environment(\.colorScheme, .dark)
        .sensoryFeedback(.selection, trigger: step)
        .sheet(isPresented: $showingCityPicker) {
            CityPickerView(selectedLocationName: model.settings.location?.name) { city in
                model.selectCity(city)
            }
            .environment(\.colorScheme, systemColorScheme)
        }
        .task {
            await model.refreshHealthOnly()
        }
    }

    // MARK: - Shell

    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let edge: Edge = goingBack ? .leading : .trailing
        return .move(edge: edge).combined(with: .opacity)
    }

    private func go(to newStep: Int) {
        goingBack = newStep < step
        withAnimation(.easeInOut(duration: 0.35)) {
            step = newStep
        }
    }

    private var topBar: some View {
        ZStack {
            HStack(spacing: 6) {
                ForEach(1...totalSteps, id: \.self) { index in
                    Capsule()
                        .fill(index <= step ? atmosphere.ink : atmosphere.ink.opacity(0.2))
                        .frame(width: 28, height: 4)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Adım \(step) / \(totalSteps)")

            HStack {
                Button {
                    go(to: step - 1)
                } label: {
                    Image(systemName: "chevron.left")
                        .accessibilityHidden(true)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(atmosphere.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Geri")
                .opacity(step > 1 ? 1 : 0)
                .disabled(step == 1)
                .accessibilityHidden(step == 1)

                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 52)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case 1: locationStep
        default: notificationStep
        }
    }

    // MARK: - Shared layout

    /// Hero + ortalı metin bloğu; boşluk esnek, Dynamic Type büyüdükçe kaydırılır.
    private func stepLayout<Hero: View, Extra: View>(
        title: LocalizedStringKey,
        body bodyText: LocalizedStringKey,
        @ViewBuilder hero: () -> Hero,
        @ViewBuilder extra: () -> Extra
    ) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)
            hero()
            // Görsel ile metin tek blok olarak ortalanır; aralarında esnek boşluk açılmaz.
            VStack(spacing: 8) {
                Text(title)
                    .font(.title.bold())
                    .tracking(-0.3)
                    .foregroundStyle(atmosphere.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(bodyText)
                    .font(.body)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 330)
            .padding(.top, 36)
            extra()
            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Step 1: Konum

    private var locationStep: some View {
        stepLayout(
            title: model.settings.location == nil ? "Hangi şehirdesiniz?" : "Vakitleriniz hazır",
            body: locationBody
        ) {
            VStack(spacing: 8) {
                cityPill
                DayArcView(
                    atmosphere: atmosphere,
                    clocks: arcClocks,
                    next: model.nextPrayer?.prayer,
                    reduceMotion: reduceMotion
                )
            }
        } extra: {
            if let error = model.locationService.lastErrorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 330)
                    .padding(.top, 16)
            }
        }
    }

    private var locationBody: LocalizedStringKey {
        if let location = model.settings.location {
            return "Bugünün vakitleri \(location.name) için hesaplandı. Başka bir şehirdeyseniz değiştirebilirsiniz."
        }
        return "Namaz vakitleri şehirden şehre değişir. Konumunuz yalnızca vakitleri hesaplamak için kullanılır, hiçbir yere gönderilmez."
    }

    private var arcClocks: [Prayer: String]? {
        guard model.settings.location != nil, let times = model.todayTimes else { return nil }
        var result: [Prayer: String] = [:]
        for entry in times.ordered {
            result[entry.prayer] = PrayerTimeFormat.clockString(for: entry.date, timeZone: model.activeTimeZone)
        }
        return result
    }

    private var cityPill: some View {
        Group {
            if let location = model.settings.location {
                // Erişilebilirlik boyutlarında yan yana sığmazsa alt alta dizilir; ekran dışına taşmaz.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        cityLabel(location.name)
                            // Etiket sıkıştırılıp "A…" gibi kesilmesin; doğal genişliğini korusun.
                            .fixedSize()
                        changeCityButton
                    }

                    VStack(spacing: 4) {
                        cityLabel(location.name)
                            .fixedSize(horizontal: false, vertical: true)
                        changeCityButton
                    }
                }
            }
        }
        .frame(minHeight: 44)
        .transition(.opacity)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: model.settings.location != nil)
    }

    private func cityLabel(_ name: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "location.fill")
                .font(.subheadline)
                .accessibilityHidden(true)
            Text(name)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(atmosphere.ink)
        .padding(.horizontal, 14)
        .frame(minHeight: 36)
        .background(atmosphere.ink.opacity(0.08), in: Capsule())
        .accessibilityElement(children: .combine)
    }

    private var changeCityButton: some View {
        Button {
            showingCityPicker = true
        } label: {
            Text("Değiştir")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(atmosphere.inkSecondary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Şehri değiştir")
    }

    // MARK: - Step 2: Bildirim

    private var notificationStep: some View {
        stepLayout(
            title: "Vakit girince haber verelim mi?",
            body: "Her vakit girdiğinde kısa bir bildirim gönderelim. Rahatsız Etmeyin açıkken de ulaşır; istediğiniz zaman kapatabilirsiniz."
        ) {
            LockScreenPreview(
                atmosphere: atmosphere,
                prayerName: model.nextPrayer?.prayer.displayName ?? Prayer.ogle.displayName,
                detail: previewDetail,
                clock: model.nextPrayer.map {
                    PrayerTimeFormat.clockString(for: $0.date, timeZone: model.activeTimeZone)
                } ?? "13:00",
                reduceMotion: reduceMotion
            )
        } extra: {
            if isDenied {
                Text("Bildirimler şu an kapalı. Açmak isterseniz telefonunuzun Ayarlar uygulamasından açabilirsiniz.")
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 330)
                    .padding(.top, 16)
            }
        }
    }

    private var previewDetail: String {
        if let next = model.nextPrayer, let location = model.settings.location {
            let clock = PrayerTimeFormat.clockString(for: next.date, timeZone: model.activeTimeZone)
            return String(localized: "\(location.name) · \(clock)")
        }
        return String(localized: "İstanbul · 13:00")
    }

    private var isDenied: Bool {
        model.healthSnapshot.authorizationStatus == .denied
    }

    // MARK: - Actions

    @ViewBuilder
    private var actionBar: some View {
        VStack(spacing: 4) {
            switch step {
            case 1:
                if model.settings.location == nil {
                    primaryButton(
                        title: "Konumumu kullan",
                        isLoading: model.locationService.isRequestingLocation
                    ) {
                        model.locationService.requestCurrentLocation(forceEmit: true)
                    }
                    .disabled(model.locationService.isRequestingLocation)
                    .accessibilityHint("Cihazınızın konumunu kullanarak vakitleri hesaplar")

                    secondaryButton(title: "Şehri listeden seç") {
                        showingCityPicker = true
                    }
                    .accessibilityHint("Türkiye'nin 81 ilinden birini listeden seçmenizi sağlar")
                } else {
                    primaryButton(title: "Devam et") { go(to: 2) }
                }
            default:
                notificationActions
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        // Büyük yazı boyutunda kaydırılan metin düğmelerin arkasından görünmesin.
        .background {
            LinearGradient(
                stops: [
                    .init(color: atmosphere.bottom.opacity(0), location: 0),
                    .init(color: atmosphere.bottom, location: 0.25)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }

    @ViewBuilder
    private var notificationActions: some View {
        if model.healthSnapshot.isAuthorized {
            primaryButton(title: "Başla") { model.completeOnboarding() }
        } else if isDenied {
            primaryButton(title: "Başla") { model.completeOnboarding() }
            secondaryButton(title: "Ayarlar'ı aç") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
        } else {
            primaryButton(
                title: "Bildirimlere izin ver",
                isLoading: isRequestingNotifications
            ) {
                requestNotifications()
            }
            .disabled(isRequestingNotifications)

            secondaryButton(title: "Şimdi değil") { model.completeOnboarding() }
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

    private func primaryButton(
        title: LocalizedStringKey,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView()
                        .tint(atmosphere.onAccent)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.headline)
                    .foregroundStyle(atmosphere.onAccent)
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                atmosphere.accent,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func secondaryButton(title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(atmosphere.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
