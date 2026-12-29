import SwiftUI
import UIKit
import VakitKit

/// Okunacak cüz ve varsa sondaki "okudum" eylemi (CO-FR-001, 003).
struct JuzReading: Identifiable {
    let juz: Int
    let completed: Set<Int>
    let markRead: () -> Void
    var id: Int { juz }
}

/// Bir cüzün Arapçası: mushaf gibi kesintisiz ya da ayet ayet mealiyle (spec 024).
struct JuzReaderView: View {
    let edition: QuranBundle.Edition
    let reading: JuzReading
    let atmosphere: Atmosphere

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @ScaledMetric(relativeTo: .title) private var arabicSize: CGFloat = 26
    @ScaledMetric(relativeTo: .body) private var meaningSize: CGFloat = 17
    @State private var juz: Int
    @State private var phase = Phase.loading
    /// Açık cüzün metni; okuma yeri her değiştiğinde yeniden kurulmaz.
    @State private var sections: [QuranText.Section] = []
    @State private var attempt = 0
    /// Görünüm ve yazı boyutu. Okuma yerleri `progress` içindedir.
    @State private var state: QuranReaderState
    @State private var progress: JuzProgress
    @State private var panel: Panel?
    @State private var chosen: QuranText.Verse?
    /// "Git" ile her gidişte metin yeni yerinden açılır.
    @State private var jump = 0
    @State private var turner = PageTurner()
    /// Yana çekilen sayfanın geldiği cüz; bırakılırsa oraya dönülür.
    @State private var origin: Int?

    private enum Phase { case loading, ready(QuranText), failed(offline: Bool) }
    private struct Request: Hashable { let sha256: String; let attempt: Int }
    private enum Panel: Identifiable {
        case go, look
        var id: Self { self }
    }

    private static let store = AppRemote.endpoints.configBaseURL.map {
        QuranStore(downloader: RemoteFileDownloader(baseURL: $0))
    }

    init(edition: QuranBundle.Edition, reading: JuzReading, atmosphere: Atmosphere) {
        self.edition = edition
        self.reading = reading
        self.atmosphere = atmosphere
        _juz = State(initialValue: reading.juz)
        let state = QuranReaderStore().load()
        _state = State(initialValue: state)
        _progress = State(initialValue: JuzProgress(edition: edition, juz: reading.juz, positions: state.positions, lines: state.lines))
    }

    private var first: VerseID { edition.juz[juz - 1] }
    private var scale: CGFloat { 1 + CGFloat(state.textStep) * 0.15 }

    var body: some View {
        VStack(spacing: 0) {
            bar
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(atmosphere.ink)
        .atmosphereBackground(atmosphere)
        .tint(atmosphere.accent)
        .sheet(item: $panel) { panel in
            Group {
                switch panel {
                case .go: goPanel
                case .look: lookPanel
                }
            }
            .foregroundStyle(atmosphere.ink)
            .tint(atmosphere.accent)
            .presentationBackground(atmosphere.top)
            .presentationDragIndicator(.visible)
            .replaySuspended()
        }
        .task(id: Request(sha256: edition.sha256, attempt: attempt)) { await load() }
        .task(id: state) {
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { save() }
        }
        .task(id: juz) { await progress.saveWhileReading { save() } }
        .onDisappear { save() }
        // Uygulama arka plandayken kapatılırsa okuma yeri kaybolmaz.
        .onChange(of: scenePhase) { _, phase in if phase != .active { save() } }
        .replaySuspended()
    }

    private func save() {
        var saved = state
        saved.positions = progress.positions
        saved.lines = progress.lines
        QuranReaderStore().save(saved)
    }

    // MARK: - Üst çubuk

    private var bar: some View {
        HStack(spacing: 8) {
            Button { dismiss() } label: { icon("xmark") }
                .glassIconButton()
                .accessibilityLabel(PanelText.string("Kapat"))
                .accessibilityIdentifier("reader.close")
            // Başlık ortada kalır.
            Color.clear.frame(width: 44, height: 1)
            Button { panel = .go } label: {
                ReaderTitle(title: juzTitle(juz), progress: progress, atmosphere: atmosphere)
            }
            .buttonStyle(.plain)
            .accessibilityHint(PanelText.string("Sure, ayet ya da cüz seç"))
            .accessibilityAddTraits([.isButton, .isHeader])
            .accessibilityIdentifier("reader.juz")
            BookmarkButton(progress: progress, bookmarks: state.bookmarks, atmosphere: atmosphere) { state.toggleBookmark($0) }
            Button { panel = .look } label: { icon("textformat.size") }
                .glassIconButton()
                .accessibilityLabel(PanelText.string("Görünüm"))
                .accessibilityIdentifier("reader.options")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.body.weight(.medium))
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .frame(width: 44, height: 44)
            .contentShape(Circle())
    }

    private func juzTitle(_ n: Int) -> String { PanelText.string("\(n). cüz", arguments: [.integer(n)]) }

    // MARK: - Metin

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
        case .ready:
            VStack(spacing: 0) {
                JuzProgressLine(progress: progress, atmosphere: atmosphere)
                ZStack {
                    scrolling(sections)
                        // Her cüz kendi okuma yerinden açılır.
                        .id([juz, jump])
                    // Metinle kardeştir: üstüne `overlay` konsa cüzle birlikte o da baştan kurulurdu.
                    PageTurn(turner: turner, atmosphere: atmosphere, began: pull,
                             moved: { if origin != nil { turner.follow($0) } }, ended: release)
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { controls }
            }
        }
    }

    @ViewBuilder private func scrolling(_ sections: [QuranText.Section]) -> some View {
        // Ekran okuyucu ayet ayet gezer.
        if state.showsMeaning || voiceOver {
            JuzVerses(sections: sections, first: first, progress: progress) { section in
                opening(section)
            } verse: { verse in
                row(verse)
            } footer: { source }
        } else {
            JuzPages(sections: sections, size: arabicSize * scale, atmosphere: atmosphere, first: first,
                     progress: progress) { section in
                opening(section)
            } page: { text, layout in
                MushafPage(text: text, chosen: chosen?.id, bookmarks: state.bookmarks, atmosphere: atmosphere, layout: layout) { verse in
                    chosen = chosen == verse ? nil : verse
                }
            } footer: { source }
        }
    }

    /// Yalnızca surenin başladığı yerde; ortasından süren surenin adı üst başlıkta yazar.
    @ViewBuilder private func opening(_ section: QuranText.Section) -> some View {
        if section.verses.first?.id.ayah == 1 {
            VStack(spacing: 8) {
                Text(verbatim: section.name)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(atmosphere.accent)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                if let basmala = section.basmala {
                    ArabicTextView(text: ArabicText.forDisplay(basmala), size: arabicSize * scale, isCentered: true)
                }
            }
            .padding(.top, section.verses.first?.id == first ? 8 : 24)
            .padding(.bottom, 6)
        }
    }

    private func row(_ verse: QuranText.Verse) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            let isMarked = state.bookmarks.contains(verse.id)
            ArabicTextView(
                text: ArabicText.verse(verse.arabic, ayah: verse.id.ayah), size: arabicSize * scale, numberColor: atmosphere.accent,
                badge: isMarked ? VerseBadge(ayah: verse.id.ayah, size: arabicSize * scale, fill: atmosphere.accent,
                                             ink: atmosphere.onAccent) : nil
            )
            // Dolu gül bir görüntüdür; ekran okuyucu yine metni okur.
            .accessibilityLabel(ArabicText.verse(verse.arabic, ayah: verse.id.ayah))
            if state.showsMeaning {
                (Text(verbatim: "\(verse.id.ayah)  ").foregroundStyle(atmosphere.accent).fontWeight(.semibold)
                    + Text(verbatim: verse.meaning).foregroundStyle(atmosphere.inkSecondary))
                    .font(.system(size: meaningSize * scale))
                    .lineSpacing(4)
                    .padding(.bottom, 8)
                Rectangle().fill(atmosphere.separator).frame(height: 0.5)
            }
        }
    }

    private var source: some View {
        Text(PanelText.string("Kaynak: \(edition.credit.label)", arguments: [.text(edition.credit.label)]))
            .font(.footnote)
            .foregroundStyle(atmosphere.inkSecondary)
            .padding(.vertical, 24)
            .accessibilityIdentifier("reader.credit")
    }

    // MARK: - Alt bölüm

    private var controls: some View {
        VStack(spacing: 12) {
            if let chosen {
                meaning(chosen)
            } else {
                if juz == reading.juz { AtJuzEnd(progress: progress) { readButton } }
                JuzBar(juz: juz, progress: progress, atmosphere: atmosphere, open: turn)
            }
        }
        .padding(16)
        // Metin çubuğun arkasında okunmaz; koyu zeminde cam onu gizlemez.
        .background(alignment: .bottom) {
            LinearGradient(colors: [atmosphere.bottom.opacity(0), atmosphere.bottom.opacity(0.94)],
                           startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    private var readButton: some View {
        Button {
            progress.clear()
            save()
            dismiss()
            reading.markRead()
        } label: {
            Text(PanelText.string("\(juz). cüzü okudum", arguments: [.integer(juz)])).hatimAction(atmosphere)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("reader.read")
    }

    /// Komşu cüze kitap sayfası gibi çevirerek geçer.
    private func turn(to target: Int) {
        guard !turner.isTurning else { return }
        let covers = turner.begin(target > juz ? .next : .previous)
        open(target)
        guard covers else { return }
        Task {
            await progress.waitUntilPlaced()
            await turner.run(to: 1)
            turner.end()
        }
    }

    private func pull(_ direction: PageTurner.Direction) {
        let target = direction == .next ? juz + 1 : juz - 1
        guard (1...Hatim.juzCount).contains(target), turner.begin(direction) else { return }
        origin = juz
        open(target)
    }

    private func release(_ isTurned: Bool) {
        guard let from = origin else { return }
        origin = nil
        Task {
            await turner.run(to: isTurned ? 1 : 0)
            if !isTurned {
                open(from)
                await progress.waitUntilPlaced()
            }
            turner.end()
        }
    }

    private func open(_ target: Int) {
        chosen = nil
        progress.open(target)
        juz = target
        if case .ready(let text) = phase { sections = text.juz(target, starts: edition.juz) }
    }

    /// Ayete gider. Mushafta ayet işaretlenip meali açılır; kesintisiz metinde yeri başka türlü bulunmaz.
    private func go(to verse: VerseID) {
        let target = QuranIndex.juz(of: verse, starts: edition.juz)
        progress.go(to: verse, inJuz: target)
        open(target)
        jump += 1
        if !state.showsMeaning, !voiceOver {
            chosen = sections.first { $0.sura == verse.sura }?.verses.first { $0.id == verse }
        }
    }

    /// Dokunulan ayetin meali; sayfa arkasında okunur kalır.
    private func meaning(_ verse: QuranText.Verse) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(verbatim: QuranIndex.label(verse.id) + " · " + PanelText.string("Meal"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(atmosphere.accent)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                let isMarked = state.bookmarks.contains(verse.id)
                Button { state.toggleBookmark(verse.id) } label: { icon(isMarked ? "bookmark.fill" : "bookmark") }
                    .buttonStyle(.plain)
                    .foregroundStyle(atmosphere.accent)
                    .accessibilityLabel(bookmarkLabel(isMarked))
                    .accessibilityIdentifier("reader.meaning.bookmark")
                Button { chosen = nil } label: { icon("xmark") }
                    .buttonStyle(.plain)
                    .accessibilityLabel(PanelText.string("Kapat"))
                    .accessibilityIdentifier("reader.meaning.close")
            }
            ViewThatFits(in: .vertical) {
                meaningText(verse)
                ScrollView { meaningText(verse) }
            }
            .frame(maxHeight: 220)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 20)
        .padding(.trailing, 8)
        .padding(.top, 4)
        .padding(.bottom, 20)
        .background(atmosphere.top, in: RoundedRectangle(cornerRadius: 28))
        .overlay { RoundedRectangle(cornerRadius: 28).strokeBorder(atmosphere.separator, lineWidth: 0.5) }
        .shadow(color: .black.opacity(0.14), radius: 14, y: 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reader.meaning")
    }

    private func meaningText(_ verse: QuranText.Verse) -> some View {
        Text(verbatim: verse.meaning)
            .font(.system(size: meaningSize * scale))
            .lineSpacing(4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 12)
    }

    // MARK: - Paneller

    private var text: QuranText? {
        if case .ready(let text) = phase { text } else { nil }
    }

    private var goPanel: some View {
        GoPanel(place: progress.place, juz: juz, starts: edition.juz, completed: reading.completed,
                bookmarks: state.bookmarks, text: text, atmosphere: atmosphere) { state.toggleBookmark($0) } go: { verse in
            panel = nil
            go(to: verse)
        } openJuz: { n in
            panel = nil
            if n != juz { open(n) }
        }
        .presentationDetents([.fraction(0.75), .large])
    }

    private var lookPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                panelTitle(PanelText.string("Görünüm"))
                Picker(PanelText.string("Görünüm"), selection: $state.showsMeaning) {
                    Text(PanelText.string("Mushaf")).tag(false)
                    Text(PanelText.string("Ayet ve meal")).tag(true)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("reader.meanings")
                Slider(
                    value: Binding(get: { Double(state.textStep) }, set: { state.textStep = Int($0.rounded()) }),
                    in: Double(QuranReaderState.textSteps.lowerBound)...Double(QuranReaderState.textSteps.upperBound),
                    step: 1
                ) {
                    Text(PanelText.string("Yazı boyutu"))
                } minimumValueLabel: {
                    Text(verbatim: "A").font(.system(size: 15)).accessibilityHidden(true)
                } maximumValueLabel: {
                    Text(verbatim: "A").font(.system(size: 26)).accessibilityHidden(true)
                }
                .accessibilityIdentifier("reader.size")
                Text(PanelText.string("Kaynak: \(edition.credit.label)", arguments: [.text(edition.credit.label)]))
                    .font(.footnote)
                    .foregroundStyle(atmosphere.inkSecondary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(260), .large])
        // Boyut değişirken arkadaki metin görünür kalır.
        .presentationBackgroundInteraction(.enabled(upThrough: .height(260)))
    }

    private func load() async {
        if case .ready = phase { return }
        phase = .loading
        guard let store = Self.store else { return phase = .failed(offline: false) }
        do {
            let text = try await store.text(edition)
            sections = text.juz(juz, starts: edition.juz)
            phase = .ready(text)
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed(offline: error is URLError)
        }
    }
}

/// Okuma yeri. Kaydırırken durmadan değişir; `JuzReaderView` gövdesinde okunmaz, yoksa her ayette
/// bütün ekran yeniden hesaplanır ve kaydırma takılır. Yalnızca aşağıdaki küçük görünümler izler.
@MainActor @Observable final class JuzProgress {
    private let edition: QuranBundle.Edition
    private(set) var juz: Int
    private(set) var positions: [Int: VerseID]
    /// Okunan satır; ekranda gösterilmez, yalnızca saklanır.
    @ObservationIgnored private(set) var lines: [Int: QuranReaderState.Line]
    var atEnd = false
    /// Metin okuma yerinden açıldı mı?
    @ObservationIgnored var isPlaced = false

    init(edition: QuranBundle.Edition, juz: Int, positions: [Int: VerseID], lines: [Int: QuranReaderState.Line]) {
        self.edition = edition
        self.juz = juz
        self.positions = positions
        self.lines = lines
    }

    private var first: VerseID { edition.juz[juz - 1] }
    var place: VerseID { positions[juz].flatMap { edition.contains($0, inJuz: juz) ? $0 : nil } ?? first }
    var line: QuranReaderState.Line? { positions[juz] == place ? lines[juz] : nil }
    var count: Int { QuranIndex.size(ofJuz: juz, starts: edition.juz) }
    var number: Int { atEnd ? count : QuranIndex.ordinal(place) - QuranIndex.ordinal(first) + 1 }

    func open(_ target: Int) {
        atEnd = false
        isPlaced = false
        juz = target
    }

    func go(to verse: VerseID, inJuz target: Int) {
        positions[target] = verse
        lines[target] = nil
    }

    func clear() {
        positions[juz] = nil
        lines[juz] = nil
    }

    func moved(to verse: VerseID, line: QuranReaderState.Line? = nil) {
        // Cüz değişirken öncekinin son yeri yenisine yazılmaz.
        guard edition.contains(verse, inJuz: juz), line != nil || positions[juz] != verse else { return }
        lines[juz] = line
        if positions[juz] != verse { positions[juz] = verse }
    }

    /// Yeni sayfa yerine oturup çizilene kadar bekler; takılırsa çevirme yine de sürer.
    func waitUntilPlaced() async {
        for _ in 0..<75 where !isPlaced { try? await Task.sleep(for: .milliseconds(16)) }
        try? await Task.sleep(for: .milliseconds(80))
    }

    /// Kaydırırken her ayette değil, ara ara diske yazar.
    func saveWhileReading(_ save: () -> Void) async {
        var saved = positions, savedLines = lines
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, saved != positions || savedLines != lines else { continue }
            saved = positions
            savedLines = lines
            save()
        }
    }
}

private struct ReaderTitle: View {
    let title: String
    let progress: JuzProgress
    let atmosphere: Atmosphere

    var body: some View {
        let place = QuranIndex.label(progress.place)
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text(title).font(.headline)
                Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
            }
            Text(verbatim: place).font(.footnote).foregroundStyle(atmosphere.inkSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title + ", " + place)
    }
}

/// Ekranın üstündeki ayete ayraç koyar ya da kaldırır.
private struct BookmarkButton: View {
    let progress: JuzProgress
    let bookmarks: [VerseID]
    let atmosphere: Atmosphere
    let toggle: (VerseID) -> Void

    var body: some View {
        let place = progress.place
        let isMarked = bookmarks.contains(place)
        Button { toggle(place) } label: {
            Image(systemName: isMarked ? "bookmark.fill" : "bookmark")
                .font(.body.weight(.medium))
                .foregroundStyle(isMarked ? AnyShapeStyle(atmosphere.accent) : AnyShapeStyle(.foreground))
                .contentTransition(.symbolEffect(.replace))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .glassIconButton()
        .sensoryFeedback(.selection, trigger: bookmarks)
        .accessibilityLabel(bookmarkLabel(isMarked))
        .accessibilityValue(QuranIndex.label(place))
        .accessibilityIdentifier("reader.bookmark")
    }
}

private func bookmarkLabel(_ isMarked: Bool) -> String {
    isMarked ? PanelText.string("Ayracı kaldır") : PanelText.string("Ayraç koy")
}

private struct JuzProgressLine: View {
    let progress: JuzProgress
    let atmosphere: Atmosphere

    var body: some View {
        ReadingProgress(fraction: Double(progress.number) / Double(progress.count), height: 3, atmosphere: atmosphere)
    }
}

private struct AtJuzEnd<Content: View>: View {
    let progress: JuzProgress
    @ViewBuilder let content: Content

    var body: some View {
        if progress.atEnd { content }
    }
}

/// Önceki ve sonraki cüz, ortada okunan ayet.
private struct JuzBar: View {
    let juz: Int
    let progress: JuzProgress
    let atmosphere: Atmosphere
    let open: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            step(-1)
            JuzCount(progress: progress, atmosphere: atmosphere)
            step(1)
        }
        .padding(6)
        // Arkadaki metin sayıların arasından okunmaz.
        .background(atmosphere.bottom.opacity(0.9), in: Capsule())
        .glassCapsule()
    }

    private func step(_ offset: Int) -> some View {
        let target = juz + offset
        let exists = (1...Hatim.juzCount).contains(target)
        let title = PanelText.string("\(target). cüz", arguments: [.integer(target)])
        return Button { open(target) } label: {
            HStack(spacing: 10) {
                if offset > 0 { Text(title) }
                Image(systemName: offset < 0 ? "chevron.left" : "chevron.right")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(atmosphere.accent)
                    .frame(width: 44, height: 44)
                    .background(atmosphere.accent.opacity(0.12), in: Circle())
                if offset < 0 { Text(title) }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(atmosphere.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: offset < 0 ? .leading : .trailing)
        .opacity(exists ? 1 : 0)
        .disabled(!exists)
        .accessibilityHidden(!exists)
        .accessibilityLabel(title)
        .accessibilityIdentifier(offset < 0 ? "reader.previous" : "reader.next")
    }
}

private struct JuzCount: View {
    let progress: JuzProgress
    let atmosphere: Atmosphere

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: "\(progress.number) / \(progress.count)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(atmosphere.ink)
            Text(PanelText.string("ayet"))
                .font(.caption2)
                .foregroundStyle(atmosphere.inkSecondary)
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("reader.count")
    }
}

private func panelTitle(_ title: String) -> some View {
    Text(title)
        .font(.headline)
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
        .accessibilityAddTraits(.isHeader)
}

/// Okunacak yeri seçer: sure ve ayet tekerlekleri, cüz listesi ya da ayraçlar (CO-FR-008, 010).
private struct GoPanel: View {
    let juz: Int
    let starts: [VerseID]
    let completed: Set<Int>
    let bookmarks: [VerseID]
    let text: QuranText?
    let atmosphere: Atmosphere
    let toggleBookmark: (VerseID) -> Void
    let go: (VerseID) -> Void
    let openJuz: (Int) -> Void
    private enum Mode { case verse, juz, bookmarks }
    @State private var mode = Mode.verse
    @State private var sura: Int
    @State private var ayah: Int

    init(place: VerseID, juz: Int, starts: [VerseID], completed: Set<Int>, bookmarks: [VerseID], text: QuranText?, atmosphere: Atmosphere,
         toggleBookmark: @escaping (VerseID) -> Void, go: @escaping (VerseID) -> Void, openJuz: @escaping (Int) -> Void) {
        self.juz = juz
        self.starts = starts
        self.completed = completed
        self.bookmarks = bookmarks
        self.text = text
        self.atmosphere = atmosphere
        self.toggleBookmark = toggleBookmark
        self.go = go
        self.openJuz = openJuz
        _sura = State(initialValue: place.sura)
        _ayah = State(initialValue: place.ayah)
    }

    var body: some View {
        VStack(spacing: 16) {
            panelTitle(PanelText.string("Git"))
            Picker(PanelText.string("Git"), selection: $mode) {
                Text(PanelText.string("Sure ve ayet")).tag(Mode.verse)
                Text(PanelText.string("Cüz")).tag(Mode.juz)
                Text(PanelText.string("Ayraçlar")).tag(Mode.bookmarks)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .accessibilityIdentifier("reader.go.mode")
            switch mode {
            case .verse: wheels
            case .juz: JuzPanel(current: juz, starts: starts, completed: completed, atmosphere: atmosphere, select: openJuz)
            case .bookmarks: bookmarkList
            }
        }
    }

    @ViewBuilder private var bookmarkList: some View {
        if bookmarks.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "bookmark").font(.title).foregroundStyle(atmosphere.accent).accessibilityHidden(true)
                Text(PanelText.string("Henüz ayraç yok. Okurken üstteki ayraç simgesine dokunun."))
                    .foregroundStyle(atmosphere.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(32)
            .frame(maxHeight: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("reader.bookmarks.empty")
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(bookmarks, id: \.self) { bookmarkRow($0) }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
    }

    /// Ayet, ilk sözlerinden tanınır.
    private func bookmarkRow(_ id: VerseID) -> some View {
        let verse = text?.verse(id)
        let n = QuranIndex.juz(of: id, starts: starts)
        return Button { go(id) } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: QuranIndex.label(id)).font(.headline)
                    Text(PanelText.string("\(n). cüz", arguments: [.integer(n)]))
                        .font(.subheadline)
                        .foregroundStyle(atmosphere.inkSecondary)
                }
                .frame(minHeight: 44)
                .padding(.trailing, 44)
                if let verse {
                    ArabicTextView(text: ArabicText.opening(verse.arabic), size: 22).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 6)
            .contentShape(RoundedRectangle(cornerRadius: 24))
        }
        .glassCard(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("reader.bookmark.\(id.sura).\(id.ayah)")
        .overlay(alignment: .topTrailing) {
            Button { toggleBookmark(id) } label: {
                Image(systemName: "bookmark.fill")
                    .font(.subheadline)
                    .foregroundStyle(atmosphere.accent)
                    .frame(width: 36, height: 36)
                    .background(atmosphere.accent.opacity(0.12), in: Circle())
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .padding(6)
            .accessibilityLabel(bookmarkLabel(true))
            .accessibilityValue(QuranIndex.label(id))
            .accessibilityIdentifier("reader.bookmark.remove.\(id.sura).\(id.ayah)")
        }
        .buttonStyle(.plain)
    }

    private var wheels: some View {
        VStack(spacing: 16) {
            HStack(spacing: 0) {
                Picker(PanelText.string("Sure"), selection: $sura) {
                    ForEach(1...QuranText.suraCount, id: \.self) { n in
                        Text(verbatim: "\(n). \(QuranIndex.name(n))").foregroundStyle(atmosphere.ink).tag(n)
                    }
                }
                .accessibilityIdentifier("reader.go.sura")
                Picker(PanelText.string("Ayet"), selection: $ayah) {
                    ForEach(1...QuranIndex.verseCount(sura), id: \.self) { n in
                        Text(verbatim: String(n)).foregroundStyle(atmosphere.ink).tag(n)
                    }
                }
                // Ayet sayısı sureyle değişir.
                .id(sura)
                .accessibilityIdentifier("reader.go.ayah")
                .containerRelativeFrame(.horizontal) { width, _ in width * 0.32 }
            }
            .pickerStyle(.wheel)
            .onChange(of: sura) { ayah = 1 }
            let verse = VerseID(sura: sura, ayah: ayah)
            Button { go(verse) } label: {
                Text(PanelText.string("\(QuranIndex.name(sura)) \(ayah). ayete git",
                                      arguments: [.text(QuranIndex.name(sura)), .integer(ayah)]))
                    .hatimAction(atmosphere)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("reader.go")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
    }
}

/// Ayarlar listesi gibi: aralık, tek başına numaradan daha çok şey söyler.
private struct JuzPanel: View {
    let current: Int
    let starts: [VerseID]
    let completed: Set<Int>
    let atmosphere: Atmosphere
    let select: (Int) -> Void

    var body: some View {
        VStack(spacing: 8) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(1...Hatim.juzCount, id: \.self) { n in
                            row(n)
                            if n < Hatim.juzCount { Rectangle().fill(atmosphere.separator).frame(height: 0.5) }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
                .onAppear { proxy.scrollTo(current, anchor: .center) }
            }
        }
    }

    private func row(_ n: Int) -> some View {
        let read = completed.contains(n)
        let selected = n == current
        return Button { select(n) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(PanelText.string("\(n). cüz", arguments: [.integer(n)]))
                        .font(.headline)
                        .foregroundStyle(selected ? atmosphere.accent : atmosphere.ink)
                    Text(verbatim: juzRange(n, starts: starts))
                        .font(.subheadline)
                        .foregroundStyle(atmosphere.inkSecondary)
                }
                Spacer(minLength: 0)
                if read { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(atmosphere.accent) }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(selected ? atmosphere.accent.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(read ? PanelText.string("okundu") : PanelText.string("okunmadı"))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("reader.juz.\(n)")
        .id(n)
    }
}

/// Ayet ayet okuma. Kaydırma yeri ayete bağlıdır; uzun cüzler tembel çizilir.
private struct JuzVerses<Opening: View, Row: View, Footer: View>: View {
    let sections: [QuranText.Section]
    let first: VerseID
    let progress: JuzProgress
    @ViewBuilder let opening: (QuranText.Section) -> Opening
    @ViewBuilder let verse: (QuranText.Verse) -> Row
    @ViewBuilder let footer: Footer
    @State private var visible: VerseID?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(sections) { section in
                    opening(section)
                    ForEach(section.verses) { verse($0).id($0.id) }
                }
                footer
            }
            .scrollTargetLayout()
            .padding(.horizontal, 22)
            .padding(.top, 8)
        }
        .scrollPosition(id: $visible, anchor: .top)
        .onAppear {
            if progress.place != first { visible = progress.place }
            progress.isPlaced = true
        }
        .onChange(of: visible) { _, verse in if let verse { progress.moved(to: verse) } }
        .onScrollGeometryChange(for: EndDistance.self, of: \.endDistance) { _, value in value.update(progress) }
    }
}

/// Mushaf gibi okuma. Yer, ekranın üstündeki satırdan bulunur.
private struct JuzPages<Opening: View, Page: View, Footer: View>: View {
    let sections: [QuranText.Section]
    let size: CGFloat
    let atmosphere: Atmosphere
    let first: VerseID
    let progress: JuzProgress
    @ViewBuilder let opening: (QuranText.Section) -> Opening
    @ViewBuilder let page: (MushafText, MushafLayout) -> Page
    @ViewBuilder let footer: Footer
    @State private var layout = MushafLayout()
    @State private var width: CGFloat = 0
    /// Arka planda dizilen sayfalar; yenisi hazır olana kadar eskisi ekranda kalır.
    @State private var texts: [MushafText] = []
    @State private var isPlaced = false
    @State private var marker = LineMarker()
    @State private var offset = Offset()

    /// Sağ kenarda satır işaretine yer kalır.
    private static var margin: CGFloat { 24 }
    // `UIColor(Color)` her çağrıda farklı sayılabilir; renkler çevrilmeden karşılaştırılır.
    /// Her karede değişir; görünümü yeniden kurmaz.
    private final class Offset { var y: CGFloat = 0 }
    private struct Composition: Equatable { let width: CGFloat, size: CGFloat, ink: Color, accent: Color }

    var body: some View {
        Group {
            if texts.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                pages
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 - 2 * Self.margin }
        // Açılışta ve yazı boyutu değişince okunan ayet ekranda kalır.
        .task(id: Composition(width: width, size: size, ink: atmosphere.ink, accent: atmosphere.accent)) {
            guard width > 0 else { return }
            let look = MushafText.Look(size: size, ink: UIColor(atmosphere.ink), accent: UIColor(atmosphere.accent))
            let composed = await MushafText.compose(sections, look: look, width: width)
            if Task.isCancelled { return }
            let isOpening = texts.isEmpty
            isPlaced = false
            texts = composed
            let target = progress.place, line = progress.line
            let height = line.map { CGFloat($0.height) }
            // Cüzün başı, sure adıyla birlikte olduğu gibi açılır.
            let scrolls = target != first || line != nil
            for _ in 0..<40 {
                try? await Task.sleep(for: .milliseconds(25))
                if Task.isCancelled { return }
                if layout.show(target, offset: line?.offset ?? 0, at: height, scrolls: scrolls, in: composed) != nil { break }
            }
            try? await Task.sleep(for: .milliseconds(50))
            if Task.isCancelled { return }
            if let y = layout.show(target, offset: line?.offset ?? 0, at: height, scrolls: false, in: composed) { marker.put(y) }
            isPlaced = true
            progress.isPlaced = true
            if isOpening, line != nil {
                marker.isShown = true
                try? await Task.sleep(for: .seconds(1.6))
                marker.isShown = false
            }
        }
    }

    /// İşaretin yanındaki satır okuma yeridir.
    private func track(_ offset: CGFloat) {
        guard isPlaced, let line = layout.line(at: offset + marker.rest) else { return }
        progress.moved(to: line.verse, line: .init(offset: line.offset, height: marker.rest))
    }

    /// Durunca işaret satırın ortasına oturur.
    private func settle(_ offset: CGFloat) {
        guard isPlaced, let line = layout.line(at: offset + marker.rest) else { return }
        let y = line.middle - offset
        // Sure adının üstündeyken en yakın satır uzaktadır.
        guard abs(y - marker.rest) <= size * 1.1 else { return }
        withAnimation(.easeOut(duration: 0.18)) { marker.y = y }
        progress.moved(to: line.verse, line: .init(offset: line.offset, height: y))
    }

    private var pages: some View {
        ScrollView {
            // Tembel değil: kaydedilen yere gidebilmek için bütün sayfaların yeri bilinmelidir.
            VStack(alignment: .leading, spacing: 8) {
                ForEach(texts, id: \.section.sura) { text in
                    opening(text.section)
                    page(text, layout)
                }
                footer
            }
            .padding(.horizontal, Self.margin)
            .padding(.top, 8)
        }
        .onScrollGeometryChange(for: CGFloat.self, of: \.contentOffset.y) { _, y in
            offset.y = y
            track(y)
        }
        .onScrollPhaseChange { _, phase in
            if phase == .idle {
                settle(offset.y)
            } else if marker.y != marker.rest {
                withAnimation(.easeOut(duration: 0.18)) { marker.y = marker.rest }
            }
        }
        .overlay {
            LineMarkerView(marker: marker, progress: progress, lineHeight: size * 2.1, atmosphere: atmosphere) { ended in
                if ended { settle(offset.y) } else { track(offset.y) }
            }
            .opacity(isPlaced ? 1 : 0)
        }
        .onScrollGeometryChange(for: EndDistance.self, of: \.endDistance) { _, value in if isPlaced { value.update(progress) } }
    }
}

/// Sona varınca "okudum" düğmesi alt boşluğu büyütür; `near` durumu düğmenin kendini gizleyip açmasını önler.
private enum EndDistance {
    case end, near, away

    @MainActor func update(_ progress: JuzProgress) {
        switch self {
        case .end: progress.atEnd = true
        case .near: break
        case .away: if progress.atEnd { progress.atEnd = false }
        }
    }
}

private extension ScrollGeometry {
    var endDistance: EndDistance {
        let left = contentSize.height + contentInsets.bottom - visibleRect.maxY
        return contentSize.height <= 0 || left > 240 ? .away : left <= 2 ? .end : .near
    }
}
