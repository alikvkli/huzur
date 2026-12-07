import CoreLocation
import HuzurKit
import SwiftUI
import UIKit

struct OnboardingView: View {
    let model: AppModel

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @ScaledMetric(relativeTo: .title) private var previewClockSize: CGFloat = 48

    @State private var showingCityPicker = false
    @State private var isRequestingNotifications = false

    private let atmosphere = Atmosphere.onboarding

    private var isLocationStepComplete: Bool {
        model.settings.location != nil
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ScrollView {
                    VStack(alignment: .leading, spacing: 32) {
                        if let location = model.settings.location {
                            notificationStep(for: location)
                                .transition(.opacity)
                        } else {
                            locationStep
                                .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 56)
                    .padding(.bottom, 40)
                    // İçerik alta yaslanır: eylemler başparmak bölgesinde kalır; büyük yazı tipinde kaydırılabilir.
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .bottomLeading)
                }
            }
            .atmosphereBackground(atmosphere)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: isLocationStepComplete)
            .toolbar(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .environment(\.colorScheme, .dark)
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

    private var locationStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Vakitleriniz, sakin ve reklamsız.")
                    .font(HuzurFont.heroName)
                    .foregroundStyle(atmosphere.ink)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Diyanet hesabıyla namaz vakitleri, vakit girince bildirim ve her gün bir ayet ile hadis.")
                    .font(.body)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("Reklam yok, takip yok. Konumunuz telefonunuzdan çıkmaz.")
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let error = model.locationService.lastErrorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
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
            }
            .padding(.top, 8)
        }
    }

    private func notificationStep(for location: SavedLocation) -> some View {
        VStack(alignment: .leading, spacing: 36) {
            VStack(alignment: .leading, spacing: 8) {
                // Seçilen şehir belirgin gösterilir; kullanıcı seçiminin alındığını hemen görür.
                HStack(alignment: .firstTextBaseline) {
                    Text(location.name)
                        .font(.title2.weight(.semibold))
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
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Şehri değiştir")
                }
                .accessibilityElement(children: .contain)
                .padding(.bottom, 12)

                Text("Sıradaki vakit")
                    .font(HuzurFont.heroLabel)
                    .foregroundStyle(atmosphere.inkSecondary)

                if let next = model.nextPrayer {
                    let clockText = PrayerTimeFormat.clockString(for: next.date, timeZone: model.activeTimeZone)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(next.prayer.displayName)
                            .font(.title.weight(.semibold))
                            .foregroundStyle(atmosphere.ink)

                        Text(clockText)
                            .font(HuzurFont.heroClock(size: previewClockSize))
                            .foregroundStyle(atmosphere.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(location.name) için sıradaki vakit \(next.prayer.displayName), saat \(clockText)")
                }
            }

            Rectangle()
                .fill(atmosphere.separator)
                .frame(height: 0.5)
                .accessibilityHidden(true)

            notificationPromptSection
        }
    }

    @ViewBuilder
    private var notificationPromptSection: some View {
        if model.healthSnapshot.isAuthorized {
            VStack(alignment: .leading, spacing: 20) {
                Text("Bildirimler açık. Vakit girince haber vereceğiz.")
                    .font(.body)
                    .foregroundStyle(atmosphere.ink)
                    .fixedSize(horizontal: false, vertical: true)

                primaryButton(title: "Başla", isLoading: false) {
                    model.completeOnboarding()
                }
            }
        } else if model.healthSnapshot.authorizationStatus == .denied {
            VStack(alignment: .leading, spacing: 20) {
                Text("Bildirimler kapalı. İsterseniz Ayarlar'dan açabilirsiniz.")
                    .font(.body)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 12) {
                    primaryButton(title: "Başla", isLoading: false) {
                        model.completeOnboarding()
                    }

                    secondaryButton(title: "Ayarlar'da aç") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 20) {
                Text("Vakit girince haber verelim mi?")
                    .font(.system(.title3, weight: .regular))
                    .foregroundStyle(atmosphere.ink)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 12) {
                    primaryButton(
                        title: "Bildirimlere izin ver",
                        isLoading: isRequestingNotifications
                    ) {
                        Task {
                            isRequestingNotifications = true
                            _ = await model.requestNotificationPermission()
                            isRequestingNotifications = false
                        }
                    }
                    .disabled(isRequestingNotifications)

                    secondaryButton(title: "Şimdi değil") {
                        model.completeOnboarding()
                    }
                    .disabled(isRequestingNotifications)
                }
            }
        }
    }

    private func primaryButton(
        title: String,
        isLoading: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView()
                        .tint(atmosphere.onAccent)
                }
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(atmosphere.onAccent)
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                atmosphere.accent,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private func secondaryButton(
        title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(atmosphere.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 12)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
