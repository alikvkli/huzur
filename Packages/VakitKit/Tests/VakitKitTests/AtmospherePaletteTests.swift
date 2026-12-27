import VakitKit
import Testing

@Suite("AtmospherePalette & WCAG Contrast Tests")
struct AtmospherePaletteTests {
    @Test("WCAG contrast ratio baseline: black vs white is 21:1 and identical colors are 1:1")
    func wcagContrastBaseline() {
        let ratio = AtmospherePalette.contrastRatio(0x000000, 0xFFFFFF)
        #expect(abs(ratio - 21.0) < 0.001)
        #expect(abs(AtmospherePalette.contrastRatio(0x232B4A, 0x232B4A) - 1.0) < 0.001)
    }

    @Test("UX-FR-001: Exact hex values from plan.md, nil -> yatsi fallback, and onboarding == imsak")
    func uxFr001_paletteMappingAndExactHexValues() {
        let imsakLight = AtmospherePalette.forPrayer(.imsak, appearance: .light)
        let imsakDark = AtmospherePalette.forPrayer(.imsak, appearance: .dark)
        #expect(imsakLight == AtmospherePalette(top: 0x232B4A, bottom: 0x4A4468, ink: 0xF3F0EA, accent: 0xE8C27A))
        #expect(imsakDark == imsakLight)
        #expect(AtmospherePalette.onboarding == imsakLight)

        #expect(
            AtmospherePalette.forPrayer(.gunes, appearance: .light)
                == AtmospherePalette(top: 0xF6EBDD, bottom: 0xEBD6BE, ink: 0x2A2420, accent: 0xB5562E)
        )
        #expect(
            AtmospherePalette.forPrayer(.gunes, appearance: .dark)
                == AtmospherePalette(top: 0x2A231D, bottom: 0x3A2E24, ink: 0xF2E8DC, accent: 0xE39A6E)
        )

        #expect(
            AtmospherePalette.forPrayer(.ogle, appearance: .light)
                == AtmospherePalette(top: 0xEEF2F0, bottom: 0xD9E4E2, ink: 0x1D2A2A, accent: 0x1F6B5C)
        )
        #expect(
            AtmospherePalette.forPrayer(.ogle, appearance: .dark)
                == AtmospherePalette(top: 0x16201F, bottom: 0x22302E, ink: 0xE6EEEC, accent: 0x6FC1AA)
        )

        #expect(
            AtmospherePalette.forPrayer(.ikindi, appearance: .light)
                == AtmospherePalette(top: 0xF3E6D0, bottom: 0xE3C9A0, ink: 0x2E2417, accent: 0x9A5B13)
        )
        #expect(
            AtmospherePalette.forPrayer(.ikindi, appearance: .dark)
                == AtmospherePalette(top: 0x2A2116, bottom: 0x3B2D1B, ink: 0xF2E6D2, accent: 0xE0A85A)
        )

        let aksamLight = AtmospherePalette.forPrayer(.aksam, appearance: .light)
        let aksamDark = AtmospherePalette.forPrayer(.aksam, appearance: .dark)
        #expect(aksamLight == AtmospherePalette(top: 0x3A2638, bottom: 0x7A3E3A, ink: 0xF7EDE6, accent: 0xF0B27A))
        #expect(aksamDark == aksamLight)

        let yatsiLight = AtmospherePalette.forPrayer(.yatsi, appearance: .light)
        let yatsiDark = AtmospherePalette.forPrayer(.yatsi, appearance: .dark)
        #expect(yatsiLight == AtmospherePalette(top: 0x0E1424, bottom: 0x1C2540, ink: 0xE9ECF4, accent: 0x9FB4E8))
        #expect(yatsiDark == yatsiLight)

        // nil prayer -> yatsi
        #expect(AtmospherePalette.forPrayer(nil, appearance: .light) == yatsiLight)
        #expect(AtmospherePalette.forPrayer(nil, appearance: .dark) == yatsiDark)
    }

    @Test("UX-NFR-001: All 9 palettes achieve >= 4.5:1 primary ink contrast, >= 4.5:1 secondary ink contrast, and readable onAccent")
    func uxNfr001_allNinePalettesMeetContrastThresholds() {
        let cases: [(name: String, palette: AtmospherePalette)] = [
            ("imsak", .forPrayer(.imsak, appearance: .light)),
            ("gunes-light", .forPrayer(.gunes, appearance: .light)),
            ("gunes-dark", .forPrayer(.gunes, appearance: .dark)),
            ("ogle-light", .forPrayer(.ogle, appearance: .light)),
            ("ogle-dark", .forPrayer(.ogle, appearance: .dark)),
            ("ikindi-light", .forPrayer(.ikindi, appearance: .light)),
            ("ikindi-dark", .forPrayer(.ikindi, appearance: .dark)),
            ("aksam", .forPrayer(.aksam, appearance: .light)),
            ("yatsi", .forPrayer(.yatsi, appearance: .light)),
        ]

        #expect(cases.count == 9)

        for entry in cases {
            let p = entry.palette
            let inkVsTop = AtmospherePalette.contrastRatio(p.ink, p.top)
            let inkVsBottom = AtmospherePalette.contrastRatio(p.ink, p.bottom)

            #expect(
                inkVsTop >= 4.5,
                "\(entry.name) ink vs top contrast \(inkVsTop) must be >= 4.5"
            )
            #expect(
                inkVsBottom >= 4.5,
                "\(entry.name) ink vs bottom contrast \(inkVsBottom) must be >= 4.5"
            )

            let secondaryVsTop = AtmospherePalette.blendedContrastRatio(
                foreground: p.ink,
                opacity: AtmospherePalette.inkSecondaryOpacity,
                over: p.top
            )
            let secondaryVsBottom = AtmospherePalette.blendedContrastRatio(
                foreground: p.ink,
                opacity: AtmospherePalette.inkSecondaryOpacity,
                over: p.bottom
            )

            #expect(
                secondaryVsTop >= 4.5,
                "\(entry.name) inkSecondary vs top contrast \(secondaryVsTop) must be >= 4.5"
            )
            #expect(
                secondaryVsBottom >= 4.5,
                "\(entry.name) inkSecondary vs bottom contrast \(secondaryVsBottom) must be >= 4.5"
            )

            #expect(
                p.onAccent == AtmospherePalette.darkOnAccentHex || p.onAccent == AtmospherePalette.lightOnAccentHex
            )
            let onAccentContrast = AtmospherePalette.contrastRatio(p.onAccent, p.accent)
            #expect(
                onAccentContrast >= 4.5,
                "\(entry.name) onAccent vs accent contrast \(onAccentContrast) must be >= 4.5"
            )
        }
    }

    @Test("Silme metni her zeminde 4,5:1 sağlar")
    func destructiveContrast() {
        for appearance in AtmospherePalette.Appearance.allCases {
            for prayer in Prayer.allCases {
                let p = AtmospherePalette.forPrayer(prayer, appearance: appearance)
                for background in [p.top, p.bottom] {
                    let ratio = AtmospherePalette.contrastRatio(p.destructive, background)
                    #expect(ratio >= 4.5, "\(prayer) \(appearance) \(ratio)")
                }
            }
        }
    }

    @Test("İbadet bölüm zemininde metinler 4,5:1 sağlar")
    func panelContrast() {
        func mix(_ top: UInt32, _ alpha: Double, _ base: UInt32) -> UInt32 {
            [16, 8, 0].reduce(0) { result, shift in
                let a = Double((top >> shift) & 0xFF), b = Double((base >> shift) & 0xFF)
                return result | UInt32((a * alpha + b * (1 - alpha)).rounded()) << shift
            }
        }
        for appearance in AtmospherePalette.Appearance.allCases {
            for prayer in Prayer.allCases {
                let p = AtmospherePalette.forPrayer(prayer, appearance: appearance)
                for base in [p.top, p.bottom] {
                    let panel = mix(p.panel.hex, p.panel.opacity, base)
                    let secondary = AtmospherePalette.blendedContrastRatio(foreground: p.ink, opacity: AtmospherePalette.inkSecondaryOpacity, over: panel)
                    let accent = AtmospherePalette.contrastRatio(p.accent, panel)
                    let soft = AtmospherePalette.contrastRatio(p.ink, mix(p.accent, AtmospherePalette.softFillOpacity, panel))
                    #expect(secondary >= 4.5, "\(prayer) \(appearance) ikincil \(secondary)")
                    #expect(accent >= 4.5, "\(prayer) \(appearance) vurgu \(accent)")
                    #expect(soft >= 4.5, "\(prayer) \(appearance) düğme \(soft)")
                }
            }
        }
    }
}
