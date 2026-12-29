import Charts
import SwiftUI
import VakitKit

struct DhikrHistoryView: View {
    let store: DhikrHistoryStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .footnote) private var chartHeight: CGFloat = 168
    @State private var history: DhikrHistory?
    @State private var dayCount = 7
    @State private var selectedDate: Date?
    @State private var confirmingClear = false
    @State private var showingError = false

    var body: some View {
        List {
            if let history {
                if history.total > 0 {
                    summary(history)
                    dailyHistory(history.lastDays(dayCount))
                    Button("Geçmişi sil", role: .destructive) { confirmingClear = true }
                } else {
                    Text("Henüz zikir geçmişi yok.")
                        .font(VakitFont.rowName)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Geçmiş")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Kapat") { dismiss() }
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { reload() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in reload() }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in reload() }
        .alert("Zikir geçmişi silinsin mi?", isPresented: $confirmingClear) {
            Button("Sil", role: .destructive, action: clear)
            Button("Vazgeç", role: .cancel) {}
        }
        .alert("Zikir geçmişine erişilemedi.", isPresented: $showingError) {
            Button("Kapat", role: .cancel) {}
        }
        .replayScreen("/dhikr/history")
    }

    private func summary(_ history: DhikrHistory) -> some View {
        Section {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 20) {
                    statistic("Bugün", history.today)
                    Spacer(minLength: 0)
                    statistic("Bu hafta", history.thisWeek)
                    Spacer(minLength: 0)
                    statistic("Toplam", history.total)
                }
                .fixedSize(horizontal: true, vertical: false)
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 12) {
                    statistic("Bugün", history.today)
                    statistic("Bu hafta", history.thisWeek)
                    statistic("Toplam", history.total)
                }
            }
            LabeledContent {
                Text("\(history.streak) gün")
                    .font(VakitFont.rowTime)
            } label: {
                Text("Gün serisi")
                    .font(VakitFont.rowName)
            }
        }
    }

    private func statistic(_ label: LocalizedStringKey, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(VakitFont.sectionLabel)
                .foregroundStyle(.secondary)
            Text(value, format: .number)
                .font(VakitFont.verse)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func dailyHistory(_ days: [DhikrHistoryDay]) -> some View {
        let selectedIndex = days.firstIndex { $0.date == selectedDate } ?? days.index(before: days.endIndex)
        let selectedDay = days[selectedIndex]

        Section {
            Picker("Zaman aralığı", selection: $dayCount) {
                Text("Son 7 gün").tag(7)
                Text("Son 30 gün").tag(30)
            }
            .pickerStyle(.segmented)
            chart(days, selectedIndex: selectedIndex)
        }

        Section {
            if selectedDay.entries.isEmpty {
                Text("Seçili günde zikir kaydı yok.")
                    .font(VakitFont.rowName)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(selectedDay.entries.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { entry in
                    LabeledContent {
                        Text(entry.count, format: .number)
                            .font(VakitFont.rowTime)
                    } label: {
                        Text(entry.name)
                            .font(VakitFont.rowName)
                    }
                }
            }
        } header: {
            HStack {
                Text(selectedDay.date, format: .dateTime.weekday(.wide).day().month())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                dayButton("Önceki gün", icon: "chevron.backward", index: selectedIndex - 1, days: days)
                dayButton("Sonraki gün", icon: "chevron.forward", index: selectedIndex + 1, days: days)
            }
            .textCase(nil)
            .font(VakitFont.rowName)
        }
    }

    private func dayButton(
        _ title: LocalizedStringKey, icon: String, index: Int, days: [DhikrHistoryDay]
    ) -> some View {
        Button {
            selectedDate = days[index].date
            AccessibilityNotification.Announcement(
                days[index].date.formatted(.dateTime.weekday(.wide).day().month())
            ).post()
        } label: {
            Label(title, systemImage: icon)
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!days.indices.contains(index))
    }

    private func chart(_ days: [DhikrHistoryDay], selectedIndex: Int) -> some View {
        let axisDays = [0, days.count / 2, days.count - 1].map(Double.init)
        return Chart {
            ForEach(days.indices, id: \.self) { index in
                let day = days[index]
                // Sayısal eksende oransal sütun genişliği sıfır olur; kenarlar açıkça verilir.
                RectangleMark(
                    xStart: .value(Text("Gün"), Double(index) - 0.34),
                    xEnd: .value(Text("Gün"), Double(index) + 0.34),
                    yStart: .value(Text("Adet"), 0),
                    yEnd: .value(Text("Adet"), day.total)
                )
                .cornerRadius(2)
                .foregroundStyle(index == selectedIndex ? Color.accentColor : Color.secondary.opacity(0.45))
                .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide).day().month()))
                .accessibilityValue(Text(day.total, format: .number))
            }
            RuleMark(x: .value(Text("Gün"), Double(selectedIndex)))
                .foregroundStyle(Color.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                .accessibilityHidden(true)
                .zIndex(-1)
        }
        .chartXScale(domain: -0.5...(Double(days.count) - 0.5))
        .chartYScale(domain: 0...max(1, days.map(\.total).max() ?? 0))
        .chartXAxis {
            AxisMarks(values: axisDays) { value in
                if let index = value.as(Double.self).map(Int.init) {
                    AxisValueLabel {
                        Text(days[index].date, format: .dateTime.day().month(.abbreviated))
                            // Son günün etiketi kenarda "1…" diye kısalmasın.
                            .fixedSize()
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(minimumStride: 1.0, desiredCount: 4))
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle().fill(.clear)
                    .contentShape(Rectangle())
                    .gesture(SpatialTapGesture().onEnded { tap in
                        guard let anchor = proxy.plotFrame else { return }
                        let plot = geometry[anchor]
                        guard plot.contains(tap.location),
                              let x = proxy.value(atX: tap.location.x - plot.minX, as: Double.self)
                        else { return }
                        let index = Int(x.rounded())
                        if days.indices.contains(index) { selectedDate = days[index].date }
                    })
                    .accessibilityHidden(true)
            }
        }
        .frame(height: chartHeight)
        .accessibilityLabel(Text("Günlük zikir sayıları"))
    }

    private func reload() {
        do {
            history = try store.load(now: AppClock.now)
        } catch {
            showingError = true
        }
    }

    private func clear() {
        do {
            try store.clear()
            selectedDate = nil
            reload()
        } catch {
            showingError = true
        }
    }
}
