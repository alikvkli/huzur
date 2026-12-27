import VakitKit
import SwiftUI

struct QadaView: View {
    let model: AppModel

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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
                    if dynamicTypeSize.isAccessibilitySize {
                        Text(PanelText.string("Kaza namazları"))
                            .font(.largeTitle.bold())
                            .foregroundStyle(atmosphere.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(PanelText.string("Kalan toplam"))
                            .font(.footnote)
                            .foregroundStyle(atmosphere.inkSecondary)
                        Text(model.tracking.qada.total, format: .number)
                            .font(VakitFont.heroClock(size: totalSize))
                            .foregroundStyle(atmosphere.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .replayMasked()
                        Text(PanelText.string("Bu ay \(monthlyCount) kaza kılındı", arguments: [.integer(monthlyCount)]))
                            .font(.footnote)
                            .foregroundStyle(atmosphere.inkSecondary)
                            .replayMasked()
                    }

                    VStack(spacing: 0) {
                        divider
                        ForEach(ObligatoryPrayer.allCases) { prayer in
                            prayerRow(prayer)
                            divider
                        }
                    }

                    if let completion = lastCompletion {
                        rowLayout {
                            Text(PanelText.string("\(completion.prayer.trackingName): 1 azaldı", arguments: [.text("\(completion.prayer.trackingName)")]))
                                .foregroundStyle(atmosphere.inkSecondary)
                                .replayMasked()
                            Button {
                                model.updateTracking {
                                    $0.qada.undo(completion.prayer, now: completion.date, timeZone: completion.timeZone)
                                }
                                lastCompletion = nil
                            } label: {
                                Text(PanelText.string("Geri al"))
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
        .navigationTitle(dynamicTypeSize.isAccessibilitySize ? "" : PanelText.string("Kaza namazları"))
        .navigationBarTitleDisplayMode(dynamicTypeSize.isAccessibilitySize ? .inline : .large)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .closesOnExternalOpen { editingPrayer = nil }
        .sheet(item: $editingPrayer) { prayer in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(PanelText.string("\(prayer.trackingName) için 0 ile 99999 arasında bir sayı girin.", arguments: [.text("\(prayer.trackingName)")]))
                            .font(.footnote)
                            .foregroundStyle(atmosphere.inkSecondary)
                        TextField(PanelText.string("Kalan kaza sayısı"), text: $countInput)
                            .accessibilityLabel(PanelText.string("Kalan kaza sayısı"))
                            .keyboardType(.numberPad)
                            .font(VakitFont.rowTime)
                            .foregroundStyle(atmosphere.ink)
                            .frame(minHeight: 44)
                        divider
                    }
                    .padding(24)
                }
                .atmosphereBackground(atmosphere)
                .navigationTitle(PanelText.string("Kaza sayısını düzenle"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(PanelText.string("İptal")) { editingPrayer = nil }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(PanelText.string("Kaydet")) {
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
        .replayScreen("/tracking/qada")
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
        return rowLayout {
            Text(prayer.trackingName)
                .foregroundStyle(atmosphere.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            Button {
                countInput = String(count)
                editingPrayer = prayer
            } label: {
                Text(count, format: .number)
                    .font(VakitFont.rowTime)
                    .foregroundStyle(atmosphere.ink)
                    .replayMasked()
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(PanelText.string("\(prayer.trackingName), \(count) kaza kaldı", arguments: [.text("\(prayer.trackingName)"), .integer(count)]))
            .accessibilityHint(PanelText.string("Kaza sayısını düzenler"))

            Button {
                guard model.tracking.qada.count(prayer) > 0 else { return }
                let completion = Completion(prayer: prayer, date: AppClock.now, timeZone: model.activeTimeZone)
                model.updateTracking {
                    $0.qada.performOne(prayer, now: completion.date, timeZone: completion.timeZone)
                }
                lastCompletion = completion
            } label: {
                Text(PanelText.string("Kıldım"))
                    .foregroundStyle(atmosphere.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(PanelText.string("\(prayer.trackingName), 1 kaza kıldım", arguments: [.text("\(prayer.trackingName)")]))
            .disabled(count == 0)
            .opacity(count == 0 ? 0.3 : 1)
        }
        .font(VakitFont.rowName)
        .buttonStyle(.plain)
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 8 : 0)
    }

    private var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))
    }

    private var divider: some View {
        Rectangle()
            .fill(atmosphere.separator)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }
}
