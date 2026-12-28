import SwiftUI
import UIKit
import VakitKit

/// Okunacak cüz ve varsa sondaki "okudum" eylemi (CO-FR-001, 003).
struct JuzReading: Identifiable {
    let juz: Int
    /// Bu cüz kullanıcıda okunmamışsa işaretler.
    let markRead: () -> Void
    var id: Int { juz }
}

/// Bir cüzün Arapçası ve meali (spec 024).
struct JuzReaderView: View {
    let edition: QuranBundle.Edition
    let reading: JuzReading
    let atmosphere: Atmosphere

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .title) private var arabicSize: CGFloat = 30
    @ScaledMetric(relativeTo: .body) private var meaningSize: CGFloat = 17
    @State private var juz: Int
    @State private var phase = Phase.loading
    @State private var attempt = 0
    @State private var state = QuranReaderStore().load()
    @State private var visible: VerseID?

    private enum Phase: Equatable { case loading, ready(QuranText), failed(offline: Bool) }
    private struct Request: Hashable { let sha256: String; let attempt: Int }

    private static let store = AppRemote.endpoints.configBaseURL.map {
        QuranStore(downloader: RemoteFileDownloader(baseURL: $0))
    }

    init(edition: QuranBundle.Edition, reading: JuzReading, atmosphere: Atmosphere) {
        self.edition = edition
        self.reading = reading
        self.atmosphere = atmosphere
        _juz = State(initialValue: reading.juz)
    }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(atmosphere.ink)
                .background(atmosphere.top.ignoresSafeArea())
                .navigationTitle(PanelText.string("\(juz). cüz", arguments: [.integer(juz)]))
                .navigationBarTitleDisplayMode(.inline)
                .toolbarColorScheme(scheme, for: .navigationBar)
                .toolbar { toolbar }
        }
        .tint(atmosphere.accent)
        .task(id: Request(sha256: edition.sha256, attempt: attempt)) { await load() }
        .onChange(of: visible) { _, verse in
            // Cüz değişirken öncekinin son yeri yenisine yazılmaz.
            if let verse, edition.contains(verse, inJuz: juz) { state.positions[juz] = verse }
        }
        .onChange(of: state) { _, state in QuranReaderStore().save(state) }
        .replaySuspended()
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(PanelText.string("Kapat")) { dismiss() }.accessibilityIdentifier("reader.close")
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                Picker(PanelText.string("Cüz seç"), selection: $juz) {
                    ForEach(1...Hatim.juzCount, id: \.self) { n in
                        Text(PanelText.string("\(n). cüz", arguments: [.integer(n)])).tag(n)
                    }
                }
            } label: { Image(systemName: "list.number") }
            .accessibilityLabel(PanelText.string("Cüz seç"))
            .accessibilityIdentifier("reader.juz")
            Menu {
                Toggle(PanelText.string("Meali göster"), isOn: $state.showsMeaning)
                Button(PanelText.string("Yazıyı büyüt"), systemImage: "textformat.size.larger") { state.textStep += 1 }
                    .disabled(state.textStep == QuranReaderState.textSteps.upperBound)
                Button(PanelText.string("Yazıyı küçült"), systemImage: "textformat.size.smaller") { state.textStep -= 1 }
                    .disabled(state.textStep == QuranReaderState.textSteps.lowerBound)
            } label: { Image(systemName: "textformat.size") }
            .accessibilityIdentifier("reader.options")
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            ProgressView()
        case .failed(let offline):
            VStack(spacing: 16) {
                Text(offline ? PanelText.string("Bağlantı yok. İnternete bağlanıp yeniden deneyin.")
                             : PanelText.string("Bir sorun oluştu. Yeniden deneyin."))
                    .multilineTextAlignment(.center)
                Button { attempt += 1 } label: { Text(PanelText.string("Tekrar dene")).hatimAction(atmosphere) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("reader.retry")
            }
            .padding(24)
        case .ready(let text):
            JuzText(sections: text.juz(juz, starts: edition.juz), visible: $visible) { verses($0) } footer: { footer }
                // Her cüz kendi okuma yerinden açılır.
                .id(juz)
                .onChange(of: juz, initial: true) { _, juz in visible = state.positions[juz] }
        }
    }

    private var scale: CGFloat { 1 + CGFloat(state.textStep) * 0.15 }

    private func verses(_ section: QuranText.Section) -> some View {
        Group {
            VStack(spacing: 12) {
                Text(verbatim: section.name).font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                if let basmala = section.basmala { arabic(basmala, alignment: .center) }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
            ForEach(section.verses) { verse in
                VStack(alignment: .leading, spacing: 10) {
                    arabic(verse.arabic + " \u{FD3F}" + Self.number(verse.id.ayah) + "\u{FD3E}", alignment: .leading)
                    if state.showsMeaning {
                        Text(verbatim: "\(verse.id.ayah). \(verse.meaning)")
                            .font(.system(size: meaningSize * scale))
                            .lineSpacing(4)
                    }
                }
                .id(verse.id)
            }
        }
    }

    /// Ekran okuyucu metni Arapça seslendirir.
    private func arabic(_ text: String, alignment: Alignment) -> some View {
        var value = AttributedString(text)
        value.languageIdentifier = "ar"
        return Text(value)
            .font(.system(size: arabicSize * scale))
            .lineSpacing(arabicSize * scale * 0.45)
            .multilineTextAlignment(alignment == .center ? .center : .leading)
            .frame(maxWidth: .infinity, alignment: alignment)
            .environment(\.layoutDirection, .rightToLeft)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 20) {
            if juz == reading.juz {
                Button {
                    state.positions[juz] = nil
                    QuranReaderStore().save(state)
                    dismiss()
                    reading.markRead()
                } label: {
                    Text(PanelText.string("\(juz). cüzü okudum", arguments: [.integer(juz)])).hatimAction(atmosphere)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("reader.read")
            }
            Text(PanelText.string("Kaynak: \(edition.credit.label)", arguments: [.text(edition.credit.label)]))
                .font(.footnote)
                .foregroundStyle(atmosphere.inkSecondary)
                .accessibilityIdentifier("reader.credit")
        }
    }

    private func load() async {
        if case .ready = phase { return }
        phase = .loading
        guard let store = Self.store else { return phase = .failed(offline: false) }
        do {
            phase = .ready(try await store.text(edition))
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed(offline: error is URLError)
        }
    }

    /// Ayet numarası Arapça rakamlarla yazılır.
    private static func number(_ value: Int) -> String {
        String(String(value).unicodeScalars.compactMap { UnicodeScalar($0.value - 0x30 + 0x0660) }.map(Character.init))
    }
}

/// Kaydırma yeri ayete bağlıdır; uzun cüzler tembel çizilir.
private struct JuzText<Section: View, Footer: View>: View {
    let sections: [QuranText.Section]
    @Binding var visible: VerseID?
    @ViewBuilder let section: (QuranText.Section) -> Section
    @ViewBuilder let footer: Footer

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                ForEach(sections) { section($0) }
                footer
            }
            .scrollTargetLayout()
            .padding(24)
        }
        .scrollPosition(id: $visible, anchor: .top)
    }
}
