import VakitKit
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
        .navigationTitle(PanelText.string("Sorun giderme"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.refreshHealthOnly()
        }
        .replayScreen("/settings/notification-health")
    }

    private var summarySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(Self.summarySentence(model: model))
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)

                if isBackgroundRefreshDenied {
                    Text(PanelText.string("Arka planda yenileme kapalı; bildirimlerin sürmesi için Vakit'i ara sıra açın."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)

            if model.healthSnapshot.authorizationStatus == .denied {
                Button(PanelText.string("Ayarlar'da aç")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            } else if model.healthSnapshot.authorizationStatus == .notDetermined {
                Button(PanelText.string("İzin ver")) {
                    Task {
                        _ = await model.requestNotificationPermission()
                    }
                }
            }
        }
    }

    private var detailsSection: some View {
        Section {
            detailRow(title: PanelText.string("İzin"), value: authorizationStatusText)
            detailRow(
                title: PanelText.string("Zamana Duyarlı"),
                value: model.healthSnapshot.timeSensitiveEnabled ? PanelText.string("Açık") : PanelText.string("Kapalı")
            )
            detailRow(
                title: PanelText.string("Planlı bildirim"),
                value: "\(model.healthSnapshot.pendingCount) / \(NotificationPlanner.systemLimit)"
            )
            detailRow(title: PanelText.string("Son planlanan"), value: lastDateText)
            detailRow(title: PanelText.string("Arka planda yenileme"), value: backgroundRefreshText)
        } header: {
            Text(PanelText.string("Ayrıntılar"))
        } footer: {
            Text(PanelText.string("iOS tek seferde en fazla 64 bildirim planlamaya izin verir; Vakit siz uygulamayı açtıkça listeyi ileriye doğru yeniler."))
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
                    Text(PanelText.string("Planı şimdi yenile"))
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
            return PanelText.string("Bildirimler kapalı. Vakit bildirimlerini almak için Ayarlar'dan izin verin.")
        case .notDetermined:
            return PanelText.string("Bildirim izni henüz verilmedi.")
        case .authorized, .provisional, .ephemeral:
            if let lastDate = model.healthSnapshot.lastFireDate {
                return PanelText.string("Bildirimler \(formattedDayMonth(lastDate, timeZone: model.activeTimeZone)) tarihine kadar planlı.", arguments: [.text("\(formattedDayMonth(lastDate, timeZone: model.activeTimeZone))")])
            }
            let anyEnabled = Prayer.allCases.contains { model.settings.preference(for: $0).enabled }
                || model.settings.verseEnabled
                || model.settings.hadithEnabled
            if !anyEnabled {
                return PanelText.string("Tüm bildirimler uygulama ayarlarından kapatılmış.")
            }
            return PanelText.string("Henüz planlanmış bildirim bulunmuyor.")
        @unknown default:
            return PanelText.string("Bildirim durumu belirlenemedi.")
        }
    }

    private var isBackgroundRefreshDenied: Bool {
        UIApplication.shared.backgroundRefreshStatus != .available
    }

    private var authorizationStatusText: String {
        switch model.healthSnapshot.authorizationStatus {
        case .authorized: PanelText.string("Açık")
        case .denied: PanelText.string("Kapalı")
        case .notDetermined: PanelText.string("Henüz sorulmadı")
        case .provisional: PanelText.string("Geçici izin")
        case .ephemeral: PanelText.string("Kısa süreli izin")
        @unknown default: PanelText.string("Bilinmiyor")
        }
    }

    private var lastDateText: String {
        guard let date = model.healthSnapshot.lastFireDate else {
            return PanelText.string("Henüz planlanmadı")
        }
        return PrayerTimeFormat.dateTimeString(for: date, timeZone: model.activeTimeZone)
    }

    private var backgroundRefreshText: String {
        switch UIApplication.shared.backgroundRefreshStatus {
        case .available: PanelText.string("Açık")
        case .denied: PanelText.string("Kapalı")
        case .restricted: PanelText.string("Kısıtlı")
        @unknown default: PanelText.string("Bilinmiyor")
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
        // Erişilebilirlik boyutlarında başlık ve değer yan yana sığmazsa alt alta dizilir.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                Text(title)
                Spacer()
                Text(value)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(value)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(PanelText.string("\(title): \(value)", arguments: [.text("\(title)"), .text("\(value)")])))
    }
}
