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
        #expect(layout.scroll(to: VerseID(sura: 2, ayah: 40), in: [text]))
        #expect(!layout.scroll(to: VerseID(sura: 3, ayah: 1), in: [text]))
        #expect(!layout.scroll(to: VerseID(sura: 2, ayah: 40), in: []))
    }
}
