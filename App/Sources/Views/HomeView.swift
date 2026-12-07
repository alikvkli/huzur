import HuzurKit
import SwiftUI

struct HomeView: View {
    let model: AppModel

    @State private var showingSettings = false
    @State private var showingCityPicker = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    nextPrayerCard
                    prayerTimesCard

                    if let verse = model.todayVerse {
                        DailyContentCard(item: verse)
                    }

                    if let hadith = model.todayHadith {
                        DailyContentCard(item: hadith)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Huzur")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingCityPicker = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "location.fill")
                                .font(.caption)
                            Text(model.settings.location?.name ?? "Şehir Seç")
                                .font(.subheadline.weight(.medium))
                        }
                    }
                    .accessibilityLabel("Konum: \(model.settings.location?.name ?? "Seçilmedi"). Değiştirmek için dokunun.")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                    .accessibilityLabel("Ayarlar")
                }
            }
            .sheet(isPresented: $showingSettings) {
                NavigationStack {
                    SettingsView(model: model)
                }
            }
            .sheet(isPresented: $showingCityPicker) {
                CityPickerView(selectedLocationName: model.settings.location?.name) { city in
                    model.selectCity(city)
                }
            }
            .task {
                // Ön plandayken vakit geçişlerinde aktif satırı ve geri sayım hedefini taze tut.
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(20))
                    guard !Task.isCancelled else { break }
                    model.refreshDerivedState(now: .now)
                }
            }
        }
    }

    @ViewBuilder
    private var nextPrayerCard: some View {
        if let next = model.nextPrayer {
            let clockText = PrayerTimeFormat.clockString(for: next.date, timeZone: model.activeTimeZone)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(model.settings.location?.name ?? "Konum", systemImage: "mappin.and.ellipse")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(shortMethodName(model.settings.method))
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.15), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                }

                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Sonraki Vakit")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Image(systemName: next.prayer.symbolName)
                                .foregroundStyle(Color.accentColor)
                            Text(next.prayer.displayName)
                                .font(.title2.bold())
                            Text("· \(clockText)")
                                .font(.title3.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Kalan Süre")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(next.date, style: .timer)
                        .font(.system(.largeTitle, design: .rounded).monospacedDigit().bold())
                        .foregroundStyle(Color.accentColor)
                        .contentTransition(.numericText())
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.accentColor.opacity(0.22), lineWidth: 1)
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Sonraki vakit \(next.prayer.displayName), saat \(clockText)")
        } else {
            ContentUnavailableView(
                "Konum Seçilmedi",
                systemImage: "location.slash",
                description: Text("Namaz vakitlerini görmek için şehir seçin veya konum izni verin.")
            )
        }
    }

    @ViewBuilder
    private var prayerTimesCard: some View {
        if let today = model.todayTimes {
            let current = model.currentPrayer?.prayer
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Bugünün Vakitleri")
                        .font(.headline)
                    Spacer()
                    Text(formattedTodayDate)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 4)

                VStack(spacing: 6) {
                    ForEach(today.ordered, id: \.prayer) { entry in
                        let isCurrent = current == entry.prayer
                        let pref = model.settings.preference(for: entry.prayer)
                        let timeString = PrayerTimeFormat.clockString(for: entry.date, timeZone: model.activeTimeZone)

                        HStack(spacing: 12) {
                            Image(systemName: entry.prayer.symbolName)
                                .font(.body)
                                .foregroundStyle(isCurrent ? Color.accentColor : .secondary)
                                .frame(width: 24)

                            Text(entry.prayer.displayName)
                                .font(isCurrent ? .body.bold() : .body)

                            if isCurrent {
                                Text("Şu an")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor, in: Capsule())
                                    .foregroundStyle(.white)
                            }

                            Spacer()

                            notificationBadge(for: pref)

                            Text(timeString)
                                .font((isCurrent ? Font.body.bold() : Font.body).monospacedDigit())
                                .foregroundStyle(isCurrent ? Color.accentColor : .primary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(
                            isCurrent
                                ? Color.accentColor.opacity(0.14)
                                : Color.clear,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(
                            "\(entry.prayer.displayName), saat \(timeString)\(isCurrent ? ", şu anki vakit" : ""), bildirim \(pref.enabled ? "açık" : "kapalı")"
                        )
                    }
                }
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    @ViewBuilder
    private func notificationBadge(for pref: PrayerPreference) -> some View {
        if !pref.enabled {
            Image(systemName: "bell.slash")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        } else if pref.sound == .silent {
            Image(systemName: "bell.and.waves.left.and.right")
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        } else {
            HStack(spacing: 3) {
                if pref.reminderMinutes > 0 {
                    Text("-\(pref.reminderMinutes)dk")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "bell.fill")
                    .font(.caption)
                    .foregroundStyle(Color.accentColor.opacity(0.8))
            }
            .accessibilityHidden(true)
        }
    }

    private var formattedTodayDate: String {
        var style = Date.FormatStyle(date: .long, time: .omitted)
        style.locale = Locale(identifier: "tr_TR")
        style.timeZone = model.activeTimeZone
        return Date.now.formatted(style)
    }

    private func shortMethodName(_ method: CalculationMethod) -> String {
        switch method {
        case .diyanet: "Diyanet"
        case .muslimWorldLeague: "MWL"
        case .isna: "ISNA"
        case .ummAlQura: "Ümmü'l-Kurâ"
        case .egypt: "Mısır"
        }
    }
}

private struct DailyContentCard: View {
    let item: DailyItem

    private var sharePayload: String {
        "“\(item.text)”\n— \(item.reference)\n\nHuzur"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    item.title,
                    systemImage: item.kind == .ayet ? "book.closed.fill" : "quote.opening"
                )
                .font(.headline)
                .foregroundStyle(Color.accentColor)

                Spacer()

                ShareLink(
                    item: sharePayload,
                    subject: Text(item.title),
                    message: Text(item.reference)
                ) {
                    Label("Paylaş", systemImage: "square.and.arrow.up")
                        .labelStyle(.iconOnly)
                        .font(.subheadline.weight(.semibold))
                        .padding(8)
                        .background(Color.accentColor.opacity(0.12), in: Circle())
                }
                .accessibilityLabel("\(item.title) paylaş")
            }

            Text(item.text)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)

            Text("— \(item.reference)")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}
