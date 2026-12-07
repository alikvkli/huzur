import HuzurKit
import SwiftUI
import UIKit

/// Bildirim sağlığı ve 64 bekleyen bildirim bütçesi tanılama ekranı. (T-026, FR-050)
struct NotificationHealthView: View {
    let model: AppModel

    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                healthRow(
                    title: "Bildirim İzni",
                    value: model.healthSnapshot.authorizationDescription,
                    symbol: model.healthSnapshot.isAuthorized ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                    tint: model.healthSnapshot.isAuthorized ? .green : .orange
                )

                healthRow(
                    title: "Zaman Duyarlı Bildirimler",
                    value: model.healthSnapshot.timeSensitiveEnabled ? "Açık" : "Kapalı / Desteklenmiyor",
                    symbol: "bell.badge.fill",
                    tint: model.healthSnapshot.timeSensitiveEnabled ? .green : .secondary
                )

                healthRow(
                    title: "Bekleyen Bildirim Sayısı",
                    value: "\(model.healthSnapshot.pendingCount) / \(NotificationPlanner.systemLimit)",
                    symbol: "tray.full.fill",
                    tint: model.healthSnapshot.pendingCount > 0 ? Color.accentColor : .secondary
                )

                healthRow(
                    title: "Planın Kapsadığı Son Tarih",
                    value: lastDateText,
                    symbol: "calendar.badge.clock",
                    tint: model.healthSnapshot.lastFireDate != nil ? Color.accentColor : .secondary
                )

                healthRow(
                    title: "Arka Plan Uygulama Yenileme",
                    value: backgroundRefreshText,
                    symbol: "arrow.clockwise.circle.fill",
                    tint: UIApplication.shared.backgroundRefreshStatus == .available ? .green : .orange
                )
            } header: {
                Text("Sistem Durumu")
            } footer: {
                Text("iOS uygulama başına en fazla 64 bekleyen yerel bildirime izin verir. Huzur, en yakın vakitleri önceliklendirir ve 64. sıraya plan bitmeden sizi uyaran bir yedek bildirim yerleştirir.")
            }

            Section {
                if model.healthSnapshot.authorizationStatus == .notDetermined {
                    Button {
                        Task {
                            _ = await model.requestNotificationPermission()
                        }
                    } label: {
                        Label("Bildirim İzni İste", systemImage: "bell.badge")
                    }
                } else if model.healthSnapshot.authorizationStatus == .denied {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    } label: {
                        Label("iOS Bildirim Ayarlarını Aç", systemImage: "arrow.up.forward.app")
                    }
                }

                Button {
                    Task {
                        await model.reschedule()
                    }
                } label: {
                    HStack {
                        Label("Bildirim Planını Şimdi Yenile", systemImage: "arrow.clockwise")
                        Spacer()
                        if model.isRescheduling {
                            ProgressView()
                        }
                    }
                }
                .disabled(model.isRescheduling)
            }
        }
        .navigationTitle("Bildirim Sağlığı")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.refreshHealthOnly()
        }
    }

    private var lastDateText: String {
        guard let date = model.healthSnapshot.lastFireDate else {
            return "Henüz planlanmadı"
        }
        return PrayerTimeFormat.dateTimeString(for: date, timeZone: model.activeTimeZone)
    }

    private var backgroundRefreshText: String {
        switch UIApplication.shared.backgroundRefreshStatus {
        case .available: "Açık"
        case .denied: "Kapalı"
        case .restricted: "Kısıtlı"
        @unknown default: "Bilinmiyor"
        }
    }

    private func healthRow(title: String, value: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(title)

            Spacer()

            Text(value)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(value)")
    }
}
