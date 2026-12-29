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
        let clock = ContinuousClock()
        // İlk açılış yazı tipini ve metin sistemini de yükler; karşılaştırma ikinci açılışladır.
        var openings: [Duration] = []
        var steps: [Duration] = []
        for _ in 0..<3 {
            let place = Place()
            let layout = MushafLayout()
            let window = UIWindow(windowScene: scene)
            window.rootViewController = UIHostingController(rootView: Reader(place: place, section: section, layout: layout))
            window.isHidden = false
            defer { window.isHidden = true }
            openings.append(clock.measure {
                window.layoutIfNeeded()
                CATransaction.flush()
            })
            try await Task.sleep(for: .milliseconds(200))
            #expect(layout.pages[2]?.view != nil)
            steps = []
            for _ in 0..<20 {
                place.step += 1
                steps.append(clock.measure {
                    window.layoutIfNeeded()
                    CATransaction.flush()
                })
                try await Task.sleep(for: .milliseconds(10))
            }
        }
        print("MUSHAF openings=\(openings) steps=\(steps)")
        #expect(steps.sorted()[10] < openings[1] / 4)
    }
}
