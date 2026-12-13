import VakitKit
import Testing

@Suite("Gökyüzü katmanı")
struct SkyTests {
    @Test("GK-FR-002: vakit aralığı evreye eşlenir")
    func phaseMapping() {
        #expect(SkyPhase(currentPrayer: .imsak) == .dawn)
        #expect(SkyPhase(currentPrayer: .gunes) == .day)
        #expect(SkyPhase(currentPrayer: .ogle) == .day)
        #expect(SkyPhase(currentPrayer: .ikindi) == .afternoon)
        #expect(SkyPhase(currentPrayer: .aksam) == .dusk)
        #expect(SkyPhase(currentPrayer: .yatsi) == .night)
        #expect(SkyPhase(currentPrayer: nil) == .night)
        for phase in SkyPhase.allCases {
            #expect(SkyPhase(currentPrayer: phase.representativePrayer) == phase)
        }
    }

    @Test("GK-NFR-002: yıldızlar tohumla sabit, sınır içinde ve sayıdan bağımsız önek")
    func starsAreDeterministic() {
        let stars = SkyStar.field(count: 110)
        #expect(stars == SkyStar.field(count: 110))
        #expect(Array(stars.prefix(35)) == SkyStar.field(count: 35))
        #expect(stars != SkyStar.field(count: 110, seed: 1))
        #expect(SkyStar.field(count: 0).isEmpty)
        #expect(stars.allSatisfy { (0...1).contains($0.x) && (0...0.8).contains($0.y) })
        #expect(stars.contains { $0.twinklePeriod != nil })
        #expect(stars.contains { $0.twinklePeriod == nil })
        for star in stars {
            for time in stride(from: 0.0, through: 10, by: 0.5) {
                #expect((0...star.brightness).contains(star.opacity(at: time)))
            }
        }
    }

    @Test("GK-NFR-002: bulut dokusu sabit, parçalı ve ön çarpılmış")
    func cloudTextureIsDeterministic() {
        let texture = SkyCloudTexture(width: 96, height: 58, seed: 7, coverage: 0.5, lit: 0xFFFFFF, shadow: 0x808080)
        let pixels = texture.pixels()
        #expect(pixels.count == 96 * 58 * 4)
        #expect(pixels == texture.pixels())
        var other = texture
        other.seed = 21
        #expect(pixels != other.pixels())

        let alphas = stride(from: 3, to: pixels.count, by: 4).map { pixels[$0] }
        #expect(alphas.contains(0), "açık gök kalmalı")
        #expect(alphas.contains { $0 > 200 }, "dolu bulut olmalı")
        for index in stride(from: 0, to: pixels.count, by: 4) {
            #expect(max(pixels[index], pixels[index + 1], pixels[index + 2]) <= pixels[index + 3])
        }
    }

    @Test("GK-NFR-002: doku yatayda dikişsiz tekrar eder")
    func cloudTextureTilesHorizontally() {
        let width = 256
        let height = 64
        let pixels = SkyCloudTexture(
            width: width, height: height, seed: 7, coverage: 0.6, lit: 0xFFFFFF, shadow: 0xFFFFFF
        ).pixels()
        for row in 0..<height {
            let first = Int(pixels[row * width * 4 + 3])
            let last = Int(pixels[(row * width + width - 1) * 4 + 3])
            #expect(abs(first - last) <= 48, "satır \(row): \(first) / \(last)")
        }
    }

    @Test("GK-NFR-002: katman kayması iki kopyayla ekranı hep kapatır")
    func cloudDriftWraps() {
        for layer in SkyCloudDrift.layers {
            for time in stride(from: 0.0, through: 5000, by: 73) {
                let x = layer.originX(at: time)
                #expect(x >= -SkyCloudDrift.tileWidth && x <= 0)
            }
        }
        #expect(SkyStyle.cloudEnvelope(atY: 0) == 1)
        #expect(SkyStyle.cloudEnvelope(atY: SkyStyle.cloudMaxY) == 0)
    }

    @Test("GK-FR-002: evre parametreleri tarife uyar")
    func styleMatchesPhase() {
        for appearance in AtmospherePalette.Appearance.allCases {
            let styles = Dictionary(uniqueKeysWithValues: SkyPhase.allCases.map {
                ($0, SkyStyle.make(phase: $0, appearance: appearance))
            })
            #expect(styles[.day]!.starCount == 0)
            #expect(styles[.afternoon]!.starCount == 0)
            #expect(styles[.night]!.starCount > styles[.dawn]!.starCount)
            #expect(styles[.night]!.starCount > styles[.dusk]!.starCount)
            #expect(styles[.dawn]!.glow != nil)
            #expect(styles[.dusk]!.glow != nil)
            #expect(styles[.night]!.glow == nil)
        }
    }

    @Test("GK-NFR-003: katmanın en yoğun hâlinde metin kontrastı 4,5:1 altına düşmez")
    func layerKeepsTextContrast() {
        let prayers: [Prayer] = [.imsak, .gunes, .ogle, .ikindi, .aksam, .yatsi]
        for appearance in AtmospherePalette.Appearance.allCases {
            for prayer in prayers {
                let palette = AtmospherePalette.forPrayer(prayer, appearance: appearance)
                let style = SkyStyle.make(phase: SkyPhase(currentPrayer: prayer), appearance: appearance)
                for y in stride(from: 0.0, through: 1.0, by: 0.01) {
                    let background = style.peakBackground(atY: y, palette: palette)
                    let primary = AtmospherePalette.contrastRatio(palette.ink, background)
                    let secondary = AtmospherePalette.blendedContrastRatio(
                        foreground: palette.ink,
                        opacity: AtmospherePalette.inkSecondaryOpacity,
                        over: background
                    )
                    #expect(primary >= 4.5, "\(prayer) \(appearance) y=\(y) ink \(primary)")
                    #expect(secondary >= 4.5, "\(prayer) \(appearance) y=\(y) ikincil \(secondary)")
                }
            }
        }
    }
}
