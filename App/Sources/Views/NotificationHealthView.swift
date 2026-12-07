import HuzurKit
import SwiftUI
import UIKit
import UserNotifications

/// Bildirim durumu ve 64 bildirim sınırı ayrıntıları ekranı. (UX-FR-023)
struct NotificationHealthView: View {
    let model: AppModel

    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            summarySection
            detailsSection
            refreshSection
        }
        .navigationTitle("Sorun giderme")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.refreshHealthOnly()
        }
    }

    private var summarySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(Self.summarySentence(model: model))
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)

                if isBackgroundRefreshDenied {
                    Text("Arka planda yenileme kapalı; bildirimlerin sürmesi için Huzur'u ara sıra açın.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)

            if model.healthSnapshot.authorizationStatus == .denied {
                Button("Ayarlar'da aç") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            } else if model.healthSnapshot.authorizationStatus == .notDetermined {
                Button("İzin ver") {
                    Task {
                        _ = await model.requestNotificationPermission()
                    }
                }
            }
        }
    }

    private var detailsSection: some View {
        Section {
            detailRow(title: "İzin", value: authorizationStatusText)
            detailRow(
                title: "Zamana Duyarlı",
                value: model.healthSnapshot.timeSensitiveEnabled ? "Açık" : "Kapalı"
            )
            detailRow(
                title: "Planlı bildirim",
                value: "\(model.healthSnapshot.pendingCount) / \(NotificationPlanner.systemLimit)"
            )
            detailRow(title: "Son planlanan", value: lastDateText)
            detailRow(title: "Arka planda yenileme", value: backgroundRefreshText)
        } header: {
            Text("Ayrıntılar")
        } footer: {
            Text("iOS tek seferde en fazla 64 bildirim planlamaya izin verir; Huzur siz uygulamayı açtıkça listeyi ileriye doğru yeniler.")
        }
    }

    private var refreshSection: some View {
        Section {
            Button {
                Task {
                    await model.reschedule()
                }
            } label: {
                HStack {
                    Text("Planı şimdi yenile")
                    Spacer()
                    if model.isRescheduling {
                        ProgressView()
                    }
                }
            }
            .disabled(model.isRescheduling)
        }
    }

    static func summarySentence(model: AppModel) -> String {
        switch model.healthSnapshot.authorizationStatus {
        case .denied:
            return "Bildirimler kapalı. Vakit bildirimlerini almak için Ayarlar'dan izin verin."
        case .notDetermined:
            return "Bildirim izni henüz verilmedi."
        case .authorized, .provisional, .ephemeral:
            if let lastDate = model.healthSnapshot.lastFireDate {
                return "Bildirimler \(formattedDayMonth(lastDate, timeZone: model.activeTimeZone)) tarihine kadar planlı."
            }
            let anyEnabled = Prayer.allCases.contains { model.settings.preference(for: $0).enabled }
                || model.settings.verseEnabled
                || model.settings.hadithEnabled
            if !anyEnabled {
                return "Tüm bildirimler uygulama ayarlarından kapatılmış."
            }
            return "Henüz planlanmış bildirim bulunmuyor."
        @unknown default:
            return "Bildirim durumu belirlenemedi."
        }
    }

    private var isBackgroundRefreshDenied: Bool {
        UIApplication.shared.backgroundRefreshStatus != .available
    }

    private var authorizationStatusText: String {
        switch model.healthSnapshot.authorizationStatus {
        case .authorized: "Açık"
        case .denied: "Kapalı"
        case .notDetermined: "Henüz sorulmadı"
        case .provisional: "Geçici izin"
        case .ephemeral: "Kısa süreli izin"
        @unknown default: "Bilinmiyor"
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

    private static func formattedDayMonth(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.timeZone = timeZone
        formatter.dateFormat = "d MMMM"
        return formatter.string(from: date)
    }

    private func detailRow(title: String, value: String) -> some View {
        HStack(spacing: 12) {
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
