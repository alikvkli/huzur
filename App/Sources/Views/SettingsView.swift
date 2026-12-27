import VakitKit
import SwiftUI

/// Ayarlar kök ekranı: gruplanmış gezinme satırları ve mevcut değerin özeti. (UX-FR-022)
struct SettingsView: View {
    private static let topRow = "settings.top"

    let model: AppModel
    @Environment(FeatureTour.self) private var tour: FeatureTour?
    @Environment(\.openURL) private var openURL
    @State private var showsFeedbackUnavailable = false

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                prayerTimesSection
                appearanceSection

                // RM-FR-005, RM-FR-010: Ramazan ayarları; İmsakiye satırı Ramazan'a 30 gün kala ve Ramazan sürerken görünür.
                if model.isRamadanFeatureAvailable {
                    RamadanSettingsSection(model: model)
                }

                contentSection
                privacySection
                aboutSection
            }
            .onChange(of: tour?.current, initial: true) { previous, step in
                if let step, step.tab == .settings {
                    withAnimation { proxy.scrollTo(step, anchor: .center) }
                } else if step == nil, previous?.tab == .settings {
                    // Tur bitince liste ortada kalmasın.
                    proxy.scrollTo(Self.topRow, anchor: .bottom)
                }
            }
        }
        .navigationTitle(PanelText.string("Ayarlar"))
        .navigationBarTitleDisplayMode(.large)
        .task {
            await model.refreshHealthOnly()
        }
        .replayScreen("/settings")
    }

    private var appearanceSection: some View {
        @Bindable var model = model

        return Section(PanelText.string("Görünüm")) {
            Picker(PanelText.string("Görünüm"), selection: $model.appearance) {
                Text(PanelText.string("Sistem")).tag(AppAppearance.system)
                Text(PanelText.string("Açık")).tag(AppAppearance.light)
                Text(PanelText.string("Koyu")).tag(AppAppearance.dark)
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("settings.appearance")
            .tourTarget(.appearance)
            .id(FeatureTour.Step.appearance)
        }
    }

    private var prayerTimesSection: some View {
        Section(PanelText.string("Vakitler")) {
            NavigationLink {
                LocationSettingsView(model: model)
            } label: {
                SettingsRow(title: PanelText.string("Konum"), systemImage: "location.fill", color: .blue, value: locationSummary, masksValue: true)
            }
            .id(Self.topRow)

            NavigationLink {
                NotificationSettingsView(model: model)
            } label: {
                SettingsRow(title: PanelText.string("Bildirimler"), systemImage: "bell.fill", color: .red, value: notificationsSummary)
                    .tourTarget(.notifications)
            }
            .id(FeatureTour.Step.notifications)

            if model.remote.flags.tracking {
                NavigationLink {
                    PrayerTrackingSettingsView(model: model)
                } label: {
                    SettingsRow(
                        title: PanelText.string("Namaz takibi"),
                        systemImage: "checkmark.circle.fill",
                        color: .green,
                        value: model.tracking.enabled ? PanelText.string("Açık") : PanelText.string("Kapalı")
                    )
                }
                .accessibilityIdentifier("settings.prayerTracking")

                NavigationLink {
                    FastingSettingsView(model: model)
                } label: {
                    SettingsRow(
                        title: PanelText.string("Oruç takibi"),
                        systemImage: "moon.fill",
                        color: .orange,
                        value: model.fasting.enabled ? PanelText.string("Açık") : PanelText.string("Kapalı")
                    )
                }
                .accessibilityIdentifier("settings.fasting")

                NavigationLink {
                    HatimSettingsView(model: model)
                } label: {
                    SettingsRow(
                        title: PanelText.string("Hatim takibi"),
                        systemImage: "book.fill",
                        color: .green,
                        value: model.hatim.enabled ? PanelText.string("Açık") : PanelText.string("Kapalı")
                    )
                }
                .accessibilityIdentifier("settings.hatim")
                .replayMasked()
            }
        }
    }

    @ViewBuilder
    private var contentSection: some View {
        let flags = model.remote.flags
        if flags.dailyContent || flags.dhikr || flags.liveActivity {
            Section(PanelText.string("İçerik")) {
                if flags.dailyContent {
                    NavigationLink {
                        DailyContentSettingsView(model: model)
                    } label: {
                        SettingsRow(title: PanelText.string("Günün ayeti ve hadisi"), systemImage: "book.fill", color: .brown, value: dailyContentSummary)
                    }
                }

                if flags.dhikr {
                    NavigationLink {
                        DhikrSettingsView(model: model)
                    } label: {
                        SettingsRow(title: PanelText.string("Zikirmatik"), image: "tesbih", color: .teal)
                    }
                }

                // RC-FR-030: Canlı Etkinlik uzaktan kapatılabilir; bayrak yalnızca satırı gizler.
                if flags.liveActivity {
                    NavigationLink {
                        LockScreenSettingsView(model: model)
                    } label: {
                        SettingsRow(
                            title: PanelText.string("Vakit geri sayımı"),
                            systemImage: "clock",
                            color: .indigo,
                            value: model.settings.liveActivityEnabled ? PanelText.string("Açık") : PanelText.string("Kapalı")
                        )
                        .tourTarget(.countdown)
                    }
                    .id(FeatureTour.Step.countdown)
                }
            }
        }
    }

    private var privacySection: some View {
        Section(PanelText.string("Gizlilik")) {
            NavigationLink {
                UsageStatisticsSettingsView(model: model)
            } label: {
                SettingsRow(
                    title: PanelText.string("Kullanım istatistiği"),
                    systemImage: "chart.bar.fill",
                    color: .gray,
                    value: model.metricsEnabled ? PanelText.string("Açık") : PanelText.string("Kapalı")
                )
            }
            .accessibilityIdentifier("settings.usageStatisticsRow")

            NavigationLink {
                SessionReplaySettingsView(model: model)
            } label: {
                SettingsRow(
                    title: PanelText.string("Ekran kaydı"),
                    systemImage: "record.circle",
                    color: .gray,
                    value: model.sessionReplayEnabled ? PanelText.string("Açık") : PanelText.string("Kapalı")
                )
            }
            .accessibilityIdentifier("settings.sessionReplayRow")
        }
    }

    private var aboutSection: some View {
        Section {
            Button {
                showsFeedbackUnavailable = !SessionRecording.openFeedback()
            } label: {
                SettingsRow(title: PanelText.string("Geri bildirim gönder"), systemImage: "bubble.left.fill", color: .blue)
            }
            .tint(.primary)
            .accessibilityIdentifier("settings_feedback")
            .alert(PanelText.string("Geri bildirim şu an açılamıyor"), isPresented: $showsFeedbackUnavailable) {
                Button(PanelText.string("Destek")) { openURL(AboutView.supportURL) }
                Button(PanelText.string("Tamam"), role: .cancel) {}
            } message: {
                Text(PanelText.string("Destek sayfamızdan bize ulaşabilirsiniz."))
            }

            NavigationLink {
                AboutView()
            } label: {
                SettingsRow(title: PanelText.string("Hakkında"), systemImage: "info", color: .gray)
            }
            .accessibilityIdentifier("settings.about")
        }
    }

    private var locationSummary: String {
        model.settings.location?.name ?? PanelText.string("Seçilmedi")
    }

    private var notificationsSummary: String {
        if model.healthSnapshot.authorizationStatus == .denied {
            return PanelText.string("İzin kapalı")
        }
        let count = Prayer.allCases.filter { model.settings.preference(for: $0).enabled }.count
        return count == 0 ? PanelText.string("Kapalı") : PanelText.string("\(count) vakit açık", arguments: [.integer(count)])
    }

    private var dailyContentSummary: String {
        var times: [String] = []
        if model.settings.verseEnabled { times.append(model.settings.verseTime.settingsText) }
        if model.settings.hadithEnabled { times.append(model.settings.hadithTime.settingsText) }
        return times.isEmpty ? PanelText.string("Kapalı") : times.joined(separator: " · ")
    }
}

extension TimeOfDay {
    /// "08:00" biçimi (baştaki sıfır korunur).
    var settingsText: String {
        String(format: "%02d:%02d", hour, minute)
    }
}

extension CalculationMethod {
    /// Dar alanlar için kısa ad. (UX-FR-022)
    var shortName: String {
        switch self {
        case .diyanet: PanelText.string("Diyanet")
        case .muslimWorldLeague: PanelText.string("MWL")
        case .isna: PanelText.string("ISNA")
        case .ummAlQura: PanelText.string("Ümmü'l-Kurâ")
        case .egypt: PanelText.string("Mısır")
        }
    }
}
