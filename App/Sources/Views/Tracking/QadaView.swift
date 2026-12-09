import HuzurKit
import SwiftUI

struct QadaView: View {
    let model: AppModel

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .largeTitle) private var totalSize: CGFloat = 40
    @State private var editingPrayer: ObligatoryPrayer?
    @State private var countInput = ""
    @State private var lastCompletion: Completion?

    private struct Completion {
        let id = UUID()
        let prayer: ObligatoryPrayer
        let date: Date
        let timeZone: TimeZone
    }

    private var atmosphere: Atmosphere {
        .forPrayer(model.currentPrayer?.prayer, colorScheme: colorScheme)
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let monthlyCount = model.tracking.qada.performed(
                inMonthOf: AppClock.adjust(context.date), timeZone: model.activeTimeZone
            )

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Kalan toplam")
                            .font(.footnote)
                            .foregroundStyle(atmosphere.inkSecondary)
                        Text(model.tracking.qada.total, format: .number)
                            .font(HuzurFont.heroClock(size: totalSize))
                            .foregroundStyle(atmosphere.ink)
                        Text("Bu ay \(monthlyCount) kaza kılındı")
                            .font(.footnote)
                            .foregroundStyle(atmosphere.inkSecondary)
                    }

                    VStack(spacing: 0) {
                        divider
                        ForEach(ObligatoryPrayer.allCases) { prayer in
                            prayerRow(prayer)
                            divider
                        }
                    }

                    if let completion = lastCompletion {
                        HStack {
                            Text("\(completion.prayer.trackingName): 1 azaldı ·")
                                .foregroundStyle(atmosphere.inkSecondary)
                            Button {
                                model.updateTracking {
                                    $0.qada.undo(completion.prayer, now: completion.date, timeZone: completion.timeZone)
                                }
                                lastCompletion = nil
                            } label: {
                                Text("Geri al")
                                    .foregroundStyle(atmosphere.accent)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        .font(.footnote)
                    }
                }
                .padding(24)
            }
        }
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .navigationTitle("Kaza namazları")
        .navigationBarTitleDisplayMode(.large)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .sheet(item: $editingPrayer) { prayer in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("\(prayer.trackingName) için 0 ile 99999 arasında bir sayı girin.")
                            .font(.footnote)
                            .foregroundStyle(atmosphere.inkSecondary)
                        TextField("Kalan kaza sayısı", text: $countInput)
                            .keyboardType(.numberPad)
                            .font(HuzurFont.rowTime)
                            .foregroundStyle(atmosphere.ink)
                            .frame(minHeight: 44)
                        divider
                    }
                    .padding(24)
                }
                .atmosphereBackground(atmosphere)
                .navigationTitle("Kaza sayısını düzenle")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("İptal") { editingPrayer = nil }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Kaydet") {
                            guard let count = parsedCount else { return }
                            model.updateTracking { $0.qada.set(prayer, to: count) }
                            if lastCompletion?.prayer == prayer { lastCompletion = nil }
                            editingPrayer = nil
                        }
                        .disabled(parsedCount == nil)
                    }
                }
            }
        }
        .task(id: lastCompletion?.id) {
            guard let id = lastCompletion?.id else { return }
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, lastCompletion?.id == id else { return }
            lastCompletion = nil
        }
    }

    private var parsedCount: Int? {
        let trimmed = countInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.compactMap(\.wholeNumberValue)
        guard !digits.isEmpty, digits.count == trimmed.count, digits.allSatisfy({ $0 < 10 }),
              let count = Int(digits.map(String.init).joined()), count <= QadaLedger.maxCount else { return nil }
        return count
    }

    private func prayerRow(_ prayer: ObligatoryPrayer) -> some View {
        let count = model.tracking.qada.count(prayer)
        return HStack {
            Text(prayer.trackingName)
                .foregroundStyle(atmosphere.ink)
            Spacer(minLength: 4)
            Button {
                countInput = String(count)
                editingPrayer = prayer
            } label: {
                Text(count, format: .number)
                    .font(HuzurFont.rowTime)
                    .foregroundStyle(atmosphere.ink)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(prayer.trackingName) kaza sayısı")
            .accessibilityValue(Text(count, format: .number))
            .accessibilityHint("Kaza sayısını düzenler")

            Button {
                guard model.tracking.qada.count(prayer) > 0 else { return }
                let completion = Completion(prayer: prayer, date: AppClock.now, timeZone: model.activeTimeZone)
                model.updateTracking {
                    $0.qada.performOne(prayer, now: completion.date, timeZone: completion.timeZone)
                }
                lastCompletion = completion
            } label: {
                Text("Kıldım")
                    .foregroundStyle(atmosphere.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(prayer.trackingName), 1 kaza kıldım")
            .disabled(count == 0)
            .opacity(count == 0 ? 0.3 : 1)
        }
        .font(HuzurFont.rowName)
        .buttonStyle(.plain)
    }

    private var divider: some View {
        Rectangle()
            .fill(atmosphere.separator)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }
}
