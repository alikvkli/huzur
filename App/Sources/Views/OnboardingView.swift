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
    private let totalSteps = 3

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView {
                stepContent
                    .id(step)
                    .transition(stepTransition)
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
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

    // MARK: - Step 1

    private var welcomeStep: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    CrescentMark(color: atmosphere.accent, size: 40)
                    Text("Huzur")
                        .font(.largeTitle.bold())
                        .foregroundStyle(atmosphere.ink)
                }
                .accessibilityElement(children: .combine)

                Text("Vakitleriniz, sakin ve reklamsız.")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(atmosphere.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 20) {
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

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "lock")
                    .font(.footnote)
                    .accessibilityHidden(true)
                Text("Reklam yok, takip yok. Konumunuz telefonunuzdan çıkmaz.")
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(atmosphere.inkSecondary)
        }
    }

    private func featureRow(symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Circle()
                .fill(atmosphere.ink.opacity(0.08))
                .frame(width: 36, height: 36)
                .overlay {
                    Image(systemName: symbol)
                        .font(.subheadline)
                        .foregroundStyle(atmosphere.ink)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(atmosphere.ink)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Step 2

    private var locationStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Vakitleri nereye göre hesaplayalım?")
                .font(.title2.weight(.semibold))
                .foregroundStyle(atmosphere.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text("Namaz vakitleri bulunduğunuz yere göre değişir. Konumunuz yalnızca bu cihazda kullanılır.")
                .font(.body)
                .foregroundStyle(atmosphere.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let location = model.settings.location {
                locationConfirmation(location)
            }

            if let error = model.locationService.lastErrorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func locationConfirmation(_ location: SavedLocation) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            hairline

            HStack(spacing: 10) {
                Image(systemName: "location.fill")
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.ink)
                    .accessibilityHidden(true)
                Text(location.name)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(atmosphere.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer(minLength: 12)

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

            if let times = model.todayTimes {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(times.ordered.enumerated()), id: \.offset) { _, entry in
                        timeCell(prayer: entry.prayer, date: entry.date)
                    }
                }
            }

            hairline
        }
    }

    private func timeCell(prayer: Prayer, date: Date) -> some View {
        let isNext = model.nextPrayer?.prayer == prayer
        let clock = PrayerTimeFormat.clockString(for: date, timeZone: model.activeTimeZone)
        return VStack(spacing: 4) {
            Text(prayer.displayName)
                .font(.caption2)
                .foregroundStyle(atmosphere.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(clock)
                .font(.footnote.monospacedDigit().weight(isNext ? .semibold : .regular))
                .foregroundStyle(atmosphere.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Circle()
                .fill(isNext ? atmosphere.accent : Color.clear)
                .frame(width: 5, height: 5)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var hairline: some View {
        Rectangle()
            .fill(atmosphere.separator)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }

    // MARK: - Step 3

    private var notificationStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Vakit girince haber verelim mi?")
                .font(.title2.weight(.semibold))
                .foregroundStyle(atmosphere.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text("Vakit bildirimleri Odak modundayken de gelir. İstediğiniz zaman Ayarlar'dan değiştirebilirsiniz.")
                .font(.body)
                .foregroundStyle(atmosphere.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            NotificationPreviewCard(
                atmosphere: atmosphere,
                prayerName: model.nextPrayer?.prayer.displayName ?? "Öğle",
                detail: previewDetail,
                reduceMotion: reduceMotion
            )
            .padding(.top, 4)

            if isDenied {
                Text("Bildirimler kapalı. İsterseniz Ayarlar'dan açabilirsiniz.")
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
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
