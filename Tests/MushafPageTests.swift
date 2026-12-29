import SwiftUI
import Testing
import UIKit
@testable import Vakit
@testable import VakitKit

@MainActor
@Suite(.serialized)
struct MushafPageTests {
    @Observable final class Place { var step = 0 }

    struct Reader: View {
        let place: Place
        let text: MushafText
        let layout: MushafLayout

        var body: some View {
            VStack {
                Text(verbatim: "\(place.step)")
                ScrollView {
                    MushafPage(text: text, chosen: nil, bookmarks: [], atmosphere: Atmosphere(palette: .onboarding), layout: layout) { _ in }
                }
            }
        }
    }

    private static let look = MushafText.Look(size: 26, ink: .black, accent: .green)

    private static func section(_ verses: Int, words: (Int) -> Int) -> QuranText.Section {
        QuranText.Section(sura: 2, name: "Bakara", basmala: nil, verses: (1...verses).map {
            QuranText.Verse(id: VerseID(sura: 2, ayah: $0),
                            arabic: Array(repeating: "ٱلرَّحْمَٰنِ", count: words($0)).joined(separator: " "), meaning: "")
        })
    }

    /// Okunan ayet kaydırırken durmadan değişir; her değişiklikte sure yeniden dizilirse ekran donar.
    @Test func movingPlaceDoesNotLayOutTheTextAgain() async throws {
        let section = Self.section(140) { _ in 14 }
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let clock = ContinuousClock()
        _ = MushafText(section: section, look: Self.look, width: 340)
        var text: MushafText?
        let composing = clock.measure { text = MushafText(section: section, look: Self.look, width: 340) }
        let place = Place()
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(
            rootView: Reader(place: place, text: try #require(text), layout: MushafLayout())
        )
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(200))
        var steps: [Duration] = []
        for _ in 0..<20 {
            place.step += 1
            steps.append(clock.measure {
                window.layoutIfNeeded()
                CATransaction.flush()
            })
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(steps.sorted()[10] < composing / 4)
    }

    /// Kaydedilen yere gidince okunan ayet, o satırda başlayan ilk ayettir; satırlar arasında da doğru bulunur.
    @Test func placeIsFoundFromTheScrolledHeight() async throws {
        let text = MushafText(section: Self.section(80) { 1 + $0 % 23 }, look: Self.look, width: 340)
        let tops = text.tops
        #expect(tops.count == 80)
        for (index, top) in tops.enumerated() {
            let firstOnLine = try #require(tops.firstIndex { abs($0 - top) < 0.5 })
            #expect(text.verse(atHeight: top)?.ayah == firstOnLine + 1)
            #expect(text.verse(atHeight: top + text.lineHeight / 2)?.ayah == firstOnLine + 1)
            // Uzun ayetin orta satırında yeni ayet başlamaz; süren ayet okunuyordur.
            if index + 1 < tops.count, tops[index + 1] - top > text.lineHeight * 1.5 {
                #expect(text.verse(atHeight: top + text.lineHeight)?.ayah == index + 1)
            }
            // Her satır, saklanan yerinden yeniden bulunur. Sayfa boyu yukarı yuvarlanır; o artık bir satır değildir.
            for row in stride(from: top, to: index + 1 < tops.count ? tops[index + 1] : text.height - 1, by: text.lineHeight) {
                let line = try #require(text.line(atHeight: row + 5))
                #expect(text.middle(of: line.verse, offset: line.offset) == line.middle && abs(line.middle - row - text.lineHeight / 2) < 1)
            }
            // Dolu gül, ayetin son satırındaki numaranın üstüne gelir.
            let mark = try #require(text.mark(of: VerseID(sura: 2, ayah: index + 1)))
            let last = try #require(text.area(of: VerseID(sura: 2, ayah: index + 1)).last)
            #expect(abs(mark.x - last.minX) < 2 && last.minY < mark.y && mark.y < last.maxY)
            // Ayetin alanının ortasına dokununca o ayet seçilir.
            let area = try #require(text.area(of: VerseID(sura: 2, ayah: index + 1)).first)
            #expect(text.verse(at: CGPoint(x: area.midX, y: area.midY))?.id.ayah == index + 1)
        }

        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let layout = MushafLayout()
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Reader(place: Place(), text: text, layout: layout))
        window.isHidden = false
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(200))
        let verse = VerseID(sura: 2, ayah: 40)
        // Kaydırma yeri ekranın pikseline yuvarlanır.
        let first = try #require(layout.show(verse, offset: 0, at: nil, scrolls: true, in: [text]))
        #expect(abs(first - text.lineHeight / 2) < 0.5)
        #expect(layout.show(VerseID(sura: 3, ayah: 1), offset: 0, at: nil, scrolls: true, in: [text]) == nil)
        #expect(layout.show(verse, offset: 0, at: nil, scrolls: true, in: []) == nil)
        // Kapanıp açılınca aynı satır aynı yükseklikte durur; yazı büyüse de satır o harfi taşır.
        let saved = try #require(text.line(atHeight: text.tops[40] + text.lineHeight))
        let shown = try #require(layout.show(saved.verse, offset: saved.offset, at: 300, scrolls: true, in: [text]))
        #expect(abs(shown - 300) < 0.5)
        let larger = MushafText(section: text.section, look: .init(size: 32, ink: .black, accent: .green), width: 340)
        let middle = try #require(larger.middle(of: saved.verse, offset: saved.offset))
        let line = try #require(larger.line(atHeight: middle))
        #expect(line.middle == middle && (line.verse == saved.verse && line.offset <= saved.offset || line.verse.ayah == saved.verse.ayah + 1))
    }
}
