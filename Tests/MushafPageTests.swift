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
        let section: QuranText.Section
        let layout: MushafLayout

        var body: some View {
            VStack {
                Text(verbatim: "\(place.step)")
                ScrollView {
                    VStack {
                        MushafPage(section: section, size: 26, atmosphere: Atmosphere(palette: .onboarding),
                                   chosen: nil, layout: layout) { _ in }
                    }
                    .padding(.horizontal, 22)
                }
            }
        }
    }

    /// Okunan ayet kaydırırken durmadan değişir; her değişiklikte bütün sure yeniden dizilirse ekran donar.
    @Test func movingPlaceDoesNotLayOutTheTextAgain() async throws {
        let words = "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ مَٰلِكِ يَوْمِ ٱلدِّينِ إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ"
        let section = QuranText.Section(sura: 2, name: "Bakara", basmala: nil, verses: (1...140).map {
            QuranText.Verse(id: VerseID(sura: 2, ayah: $0), arabic: words, meaning: "")
        })
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let place = Place()
        let layout = MushafLayout()
        window.rootViewController = UIHostingController(rootView: Reader(place: place, section: section, layout: layout))
        window.isHidden = false
        defer { window.isHidden = true }
        let clock = ContinuousClock()
        let first = clock.measure {
            window.layoutIfNeeded()
            CATransaction.flush()
        }
        try await Task.sleep(for: .milliseconds(500))
        let view = try #require(layout.pages[2]?.view)
        let text = view.attributedText

        var steps: [Duration] = []
        for _ in 0..<20 {
            place.step += 1
            steps.append(clock.measure {
                window.layoutIfNeeded()
                CATransaction.flush()
            })
            try await Task.sleep(for: .milliseconds(20))
        }
        let size = CGSize(width: view.bounds.width, height: .greatestFiniteMagnitude)
        let measure = (0..<4).map { _ in clock.measure { _ = view.sizeThatFits(size) } }
        view.setNeedsLayout()
        let after = clock.measure { window.layoutIfNeeded(); CATransaction.flush() }
        let lookup = clock.measure { for y in stride(from: 0.0, to: 20_000, by: 100) { _ = layout.verse(at: y) } }
        print("MUSHAF first=\(first) steps=\(steps) sizeThatFits=\(measure) after=\(after) lookup200=\(lookup) bounds=\(view.bounds)")
        func tree(_ v: UIView, _ depth: Int) {
            print("MUSHAF", String(repeating: " ", count: depth), type(of: v), type(of: v.layer), v.frame,
                  (v.layer.contents as AnyObject?).map { "\($0)".prefix(90) } ?? "-")
            v.subviews.forEach { tree($0, depth + 1) }
        }
        tree(view, 0)
        #expect(view.attributedText === text || view.attributedText == text)
        #expect(try #require(steps.sorted().dropLast(2).last) < first / 4)
    }
}
