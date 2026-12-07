import HuzurKit
import SwiftUI

/// Ramazan modunda ana ekranın kahraman alanı ve altındaki bilgi satırları. (RM-FR-020, RM-FR-021, RM-FR-036, RM-FR-040, RM-FR-060)
///
/// Kart, kapsül ya da yeni renk yoktur; zemin şu anki vaktin atmosferidir. Kalan süre saniyesizdir ve dakikada bir güncellenir.
struct RamadanHomeSection: View {
    let model: AppModel
    let snapshot: RamadanSnapshot
    let atmosphere: Atmosphere
    let now: Date

    private let copy = RamadanCopy.shipped

    @ScaledMetric(relativeTo: .largeTitle) private var heroClockSize: CGFloat = HuzurFont.heroClockSize
    @State private var showingImsakiye = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let target = snapshot.target {
                hero(target: target)
            } else if let greeting = copy.bayramGreeting {
                // Son günün iftarından sonra; metin #39 onayına bağlıdır.
                Text(verbatim: greeting)
                    .font(.title3)
                    .foregroundStyle(atmosphere.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("home.ramadanGreeting")
            }

            infoLines
                .padding(.top, snapshot.target == nil ? 0 : 16)

            if showsSahurPrompt {
                SahurPromptView(model: model, atmosphere: atmosphere)
                    .padding(.top, 20)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $showingImsakiye) {
            NavigationStack {
                ImsakiyeView(model: model, period: snapshot.period, isModal: true)
            }
        }
    }

    /// RM-FR-036: ilk Ramazan gününde (kullanıcının mod etkinken ilk açılışında) bir kez sorulur.
    private var showsSahurPrompt: Bool {
        !model.settings.sahurPromptShown && model.settings.sahurReminderMinutes == 0
    }

    private func hero(target: RamadanTarget) -> some View {
        let label = copy.targetLabel(target.kind)
        let clock = PrayerTimeFormat.clockString(for: target.date, timeZone: model.activeTimeZone)
        let remaining = RemainingTimeFormatter.string(from: now, to: target.date)

        return VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: label)
                .font(HuzurFont.heroName)
                .foregroundStyle(atmosphere.ink)

            Text(verbatim: clock)
                .font(HuzurFont.heroClock(size: heroClockSize))
                .foregroundStyle(atmosphere.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(verbatim: remaining)
                .font(HuzurFont.remaining)
                .foregroundStyle(atmosphere.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // RM-NFR-002: "İftar, saat 18:42, 2 sa 14 dk sonra" tek öğe olarak okunur.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(label), saat \(clock), \(remaining)"))
        .accessibilityIdentifier("home.ramadanHero")
    }

    @ViewBuilder
    private var infoLines: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let dayLine = copy.dayLine(snapshot.dayNumber) {
                Text(verbatim: dayLine)
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.ink)
            }

            if let special = RamadanSpecialDay.forDay(snapshot.dayNumber, dayCount: snapshot.period.dayCount),
               let line = copy.specialDayLine(special) {
                Text(verbatim: line)
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.inkSecondary)
            }

            if snapshot.period.isEstimated {
                Text("Tarihler tahminidir")
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
                    .accessibilityIdentifier("home.ramadanEstimated")
            }

            Button {
                showingImsakiye = true
            } label: {
                HStack(spacing: 4) {
                    Text("İmsakiye")
                        .font(.subheadline.weight(.medium))
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .foregroundStyle(atmosphere.ink)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Ramazan'ın tüm günlerinin vakitlerini gösterir")
            .accessibilityIdentifier("home.imsakiyeLink")
        }
    }
}

/// "Sahur hatırlatması ister misiniz?" sorusu; yanıt ne olursa olsun bir daha sorulmaz. (RM-FR-036, Kararlar 2)
private struct SahurPromptView: View {
    let model: AppModel
    let atmosphere: Atmosphere

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sahur hatırlatması ister misiniz?")
                .font(.body)
                .foregroundStyle(atmosphere.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text("İmsak'tan 45 dakika önce hatırlatılır. Ayarlar'dan değiştirebilirsiniz.")
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 24) {
                Button {
                    model.updateSettings {
                        $0.sahurReminderMinutes = 45
                        $0.sahurPromptShown = true
                    }
                } label: {
                    Text("Evet")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(atmosphere.ink)
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("home.sahurPrompt.yes")

                Button {
                    model.updateSettings { $0.sahurPromptShown = true }
                } label: {
                    Text("Hayır")
                        .font(.body)
                        .foregroundStyle(atmosphere.inkSecondary)
                        .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("home.sahurPrompt.no")
            }
            .buttonStyle(.plain)
        }
        .accessibilityElement(children: .contain)
    }
}
