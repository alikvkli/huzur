import CoreLocation
import HuzurKit
import SwiftUI

struct OnboardingView: View {
    let model: AppModel

    @State private var showingCityPicker = false
    @State private var isRequestingNotifications = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    headerSection
                    privacyCard
                    locationSection
                    notificationSection
                    continueButton
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .sheet(isPresented: $showingCityPicker) {
                CityPickerView(selectedLocationName: model.settings.location?.name) { city in
                    model.selectCity(city)
                }
            }
            .task {
                await model.refreshHealthOnly()
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 44))
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)

            Text("Huzur'a Hoş Geldiniz")
                .font(.largeTitle.bold())

            Text("Diyanet uyumlu namaz vakitleri, kaçmayan ezan bildirimleri ve her gün doğrulanmış bir ayet ile hadis.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 12)
    }

    private var privacyCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.shield.fill")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("Reklamsız ve Takipsiz")
                    .font(.headline)
                Text("Konumunuz hiçbir sunucuya gönderilmez. Vakit hesabı tamamen cihazınızda ve çevrimdışı yapılır.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var locationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("1. Konumunuzu Belirleyin", systemImage: "location.circle.fill")
                .font(.headline)

            if let location = model.settings.location {
                HStack {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Color.accentColor)
                    Text("Seçilen konum: **\(location.name)**")
                        .font(.subheadline)
                    Spacer()
                }
                .padding(12)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Seçilen konum \(location.name)")
            }

            Button {
                model.locationService.requestCurrentLocation(forceEmit: true)
            } label: {
                HStack {
                    if model.locationService.isRequestingLocation {
                        ProgressView()
                            .padding(.trailing, 4)
                    } else {
                        Image(systemName: "location.fill")
                    }
                    Text("Konumumu Kullan")
                        .fontWeight(.semibold)
                    Spacer()
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(model.locationService.isRequestingLocation)
            .accessibilityHint("Cihazınızın GPS konumunu kullanarak vakitleri hesaplar")

            Button {
                showingCityPicker = true
            } label: {
                HStack {
                    Image(systemName: "building.2.fill")
                    Text("Şehir Seç (Konum İzni Olmadan)")
                        .fontWeight(.semibold)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityHint("Türkiye'nin 81 ilinden birini listeden seçmenizi sağlar")

            if let error = model.locationService.lastErrorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var notificationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("2. Vakit ve Günlük İçerik Bildirimleri", systemImage: "bell.badge.fill")
                .font(.headline)

            Text("Vakit girişlerini ve seçtiğiniz saatlerde günün ayeti ile hadisini bildirim panelinde görmek için izin verin.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button {
                Task {
                    isRequestingNotifications = true
                    _ = await model.requestNotificationPermission()
                    isRequestingNotifications = false
                }
            } label: {
                HStack {
                    Image(systemName: model.healthSnapshot.isAuthorized ? "checkmark.circle.fill" : "bell.fill")
                        .foregroundStyle(model.healthSnapshot.isAuthorized ? .green : Color.accentColor)
                    Text(
                        model.healthSnapshot.isAuthorized
                            ? "Bildirim İzni Verildi"
                            : (model.healthSnapshot.authorizationStatus == .denied
                                ? "Bildirim İzni Kapalı (Ayarlar'dan Açılabilir)"
                                : "Bildirimlere İzin Ver")
                    )
                    .fontWeight(.semibold)
                    Spacer()
                }
                .padding(14)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isRequestingNotifications || model.healthSnapshot.isAuthorized)
        }
    }

    private var continueButton: some View {
        Button {
            Task {
                if model.healthSnapshot.authorizationStatus == .notDetermined {
                    _ = await model.requestNotificationPermission()
                }
                model.completeOnboarding()
            }
        } label: {
            Text("Devam Et")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(model.settings.location == nil)
        .padding(.top, 8)
        .accessibilityHint(model.settings.location == nil ? "Önce bir konum veya şehir seçin" : "Ana ekrana geçer")
    }
}
