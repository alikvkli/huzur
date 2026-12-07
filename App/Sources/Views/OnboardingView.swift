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
    @State private var welcomeAppeared = false

    private let atmosphere = Atmosphere.onboarding
    private let totalSteps = 3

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
        case 1: welcomeStep
        case 2: locationStep
        default: notificationStep
        }
    }

    // MARK: - Shared layout

    /// Hero + ortalı metin bloğu; boşluk esnek, Dynamic Type büyüdükçe kaydırılır.
    private func stepLayout<Hero: View, Extra: View>(
        title: String,
        body bodyText: String,
        @ViewBuilder hero: () -> Hero,
        @ViewBuilder extra: () -> Extra
    ) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)
            hero()
            Spacer(minLength: 24)
            VStack(spacing: 8) {
                Text(title)
                    .font(.title.bold())
                    .tracking(-0.3)
                    .foregroundStyle(atmosphere.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(bodyText)
                    .font(.body)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 330)
            .accessibilityElement(children: .combine)
            extra()
            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Step 1

    private var welcomeStep: some View {
        stepLayout(
            title: "Huzur'a hoş geldiniz",
            body: "Vakitleriniz, sakin ve reklamsız."
        ) {
            welcomeHero
        } extra: {
            VStack(alignment: .leading, spacing: 16) {
                featureRow(
                    symbol: "clock",
                    title: "Diyanet hesabıyla vakitler",
                    detail: "Bulunduğunuz yer için, cihazınızda ve çevrimdışı hesaplanır."
                )
                featureRow(
                    symbol: "bell",
                    title: "Vakit girince bildirim",
                    detail: "Her vakit için sesi ve hatırlatmayı siz seçersiniz."
                )
                featureRow(
                    symbol: "book",
                    title: "Her gün bir ayet ve hadis",
                    detail: "Meali ve künyesiyle, sade bir okuma."
                )
            }
            .frame(maxWidth: 330, alignment: .leading)
            .padding(.top, 32)
        }
    }

    private var welcomeHero: some View {
        ZStack {
            RadialGradient(
                colors: [atmosphere.accent.opacity(0.28), .clear],
                center: .center,
                startRadius: 0,
                endRadius: 110
            )
            .frame(width: 220, height: 220)

            ForEach([112.0, 160.0, 208.0], id: \.self) { diameter in
                Circle()
                    .stroke(atmosphere.ink.opacity(0.06), lineWidth: 0.75)
                    .frame(width: diameter, height: diameter)
            }

            CrescentMark(color: atmosphere.accent, size: 72)
        }
        .frame(width: 208, height: 144)
        .scaleEffect(welcomeAppeared || reduceMotion ? 1 : 0.92)
        .opacity(welcomeAppeared || reduceMotion ? 1 : 0)
        .onAppear {
            guard !welcomeAppeared else { return }
            withAnimation(.easeOut(duration: 0.8)) { welcomeAppeared = true }
        }
        .accessibilityHidden(true)
    }

    private func featureRow(symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 24))
                .foregroundStyle(atmosphere.accent)
                .frame(width: 40)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(atmosphere.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Step 2

    private var locationStep: some View {
        stepLayout(
            title: "Vakitleri nereye göre hesaplayalım?",
            body: "Namaz vakitleri bulunduğunuz yere göre değişir. Konumunuz yalnızca bu cihazda kullanılır."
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

    private var arcClocks: [Prayer: String]? {
        guard model.settings.location != nil, let times = model.todayTimes else { return nil }
        var result: [Prayer: String] = [:]
        for entry in times.ordered {
            result[entry.prayer] = PrayerTimeFormat.clockString(for: entry.date, timeZone: model.activeTimeZone)
        }
        return result
    }

    private var cityPill: some View {
        HStack(spacing: 8) {
            if let location = model.settings.location {
                HStack(spacing: 6) {
                    Image(systemName: "location.fill")
                        .font(.subheadline)
                        .accessibilityHidden(true)
                    Text(location.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(atmosphere.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(atmosphere.ink.opacity(0.08), in: Capsule())
                .accessibilityElement(children: .combine)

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
        }
        .frame(minHeight: 44)
        .transition(.opacity)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: model.settings.location != nil)
    }

    // MARK: - Step 3

    private var notificationStep: some View {
        stepLayout(
            title: "Vakit girince haber verelim mi?",
            body: "Vakit bildirimleri Odak modundayken de gelir. İstediğiniz zaman Ayarlar'dan değiştirebilirsiniz."
        ) {
            LockScreenPreview(
                atmosphere: atmosphere,
                prayerName: model.nextPrayer?.prayer.displayName ?? "Öğle",
                detail: previewDetail,
                clock: model.nextPrayer.map {
                    PrayerTimeFormat.clockString(for: $0.date, timeZone: model.activeTimeZone)
                } ?? "13:00",
                reduceMotion: reduceMotion
            )
        } extra: {
            if isDenied {
                Text("Bildirimler kapalı. İsterseniz Ayarlar'dan açabilirsiniz.")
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
            return "\(location.name) · \(clock)"
        }
        return "İstanbul · 13:00"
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
                HStack(spacing: 8) {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .accessibilityHidden(true)
                    Text("Reklam yok, takip yok. Konumunuz telefonunuzdan çıkmaz.")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(atmosphere.inkSecondary)
                .accessibilityElement(children: .combine)
                .padding(.bottom, 8)
                primaryButton(title: "Başlayalım") { go(to: 2) }
            case 2:
                if model.settings.location == nil {
                    primaryButton(
                        title: "Bulunduğum yeri kullan",
                        isLoading: model.locationService.isRequestingLocation
                    ) {
                        model.locationService.requestCurrentLocation(forceEmit: true)
                    }
                    .disabled(model.locationService.isRequestingLocation)
                    .accessibilityHint("Cihazınızın konumunu kullanarak vakitleri hesaplar")

                    secondaryButton(title: "Şehir listesinden seçin") {
                        showingCityPicker = true
                    }
                    .accessibilityHint("Türkiye'nin 81 ilinden birini listeden seçmenizi sağlar")
                } else {
                    primaryButton(title: "Devam et") { go(to: 3) }
                }
            default:
                notificationActions
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(atmosphere.bottom.opacity(0.001))
    }

    @ViewBuilder
    private var notificationActions: some View {
        if model.healthSnapshot.isAuthorized {
            primaryButton(title: "Başla") { model.completeOnboarding() }
        } else if isDenied {
            primaryButton(title: "Başla") { model.completeOnboarding() }
            secondaryButton(title: "Ayarlar'da aç") {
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
        title: String,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView()
                        .tint(atmosphere.onAccent)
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

    private func secondaryButton(title: String, action: @escaping () -> Void) -> some View {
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
