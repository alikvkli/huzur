import Foundation

/// Güneşin deklinasyonu ve zaman denklemi (NOAA / U.S. Naval Observatory yaklaşımı). (FR-001)
struct SolarPosition: Sendable {
    /// Derece
    let declination: Double
    /// Saat
    let equationOfTime: Double

    init(julianDay jd: Double) {
        let d = jd - 2451545.0
        let g = Angle.normalize(357.529 + 0.98560028 * d)
        let q = Angle.normalize(280.459 + 0.98564736 * d)
        let l = Angle.normalize(q + 1.915 * Angle.sin(g) + 0.020 * Angle.sin(2 * g))
        let e = 23.439 - 0.00000036 * d

        let ra = Angle.atan2(Angle.cos(e) * Angle.sin(l), Angle.cos(l)) / 15
        declination = Angle.asin(Angle.sin(e) * Angle.sin(l))
        var eqt = q / 15 - Angle.normalizeHour(ra)
        if eqt > 12 { eqt -= 24 } else if eqt < -12 { eqt += 24 }
        equationOfTime = eqt
    }

    /// Gregoryen takvim tarihinin 0h UT Julian günü.
    static func julianDay(year: Int, month: Int, day: Int) -> Double {
        var y = year, m = month
        if m <= 2 { y -= 1; m += 12 }
        let a = (Double(y) / 100).rounded(.down)
        let b = 2 - a + (a / 4).rounded(.down)
        return (365.25 * Double(y + 4716)).rounded(.down)
            + (30.6001 * Double(m + 1)).rounded(.down)
            + Double(day) + b - 1524.5
    }
}

/// Derece tabanlı trigonometri yardımcıları.
enum Angle {
    static func rad(_ d: Double) -> Double { d * .pi / 180 }
    static func deg(_ r: Double) -> Double { r * 180 / .pi }
    static func sin(_ d: Double) -> Double { Foundation.sin(rad(d)) }
    static func cos(_ d: Double) -> Double { Foundation.cos(rad(d)) }
    static func tan(_ d: Double) -> Double { Foundation.tan(rad(d)) }
    static func asin(_ x: Double) -> Double { deg(Foundation.asin(x)) }
    static func acos(_ x: Double) -> Double { deg(Foundation.acos(x)) }
    static func atan(_ x: Double) -> Double { deg(Foundation.atan(x)) }
    static func atan2(_ y: Double, _ x: Double) -> Double { deg(Foundation.atan2(y, x)) }
    static func acot(_ x: Double) -> Double { deg(Foundation.atan(1 / x)) }

    static func normalize(_ a: Double) -> Double { wrap(a, 360) }
    static func normalizeHour(_ h: Double) -> Double { wrap(h, 24) }
    private static func wrap(_ a: Double, _ b: Double) -> Double {
        let r = a.truncatingRemainder(dividingBy: b)
        return r < 0 ? r + b : r
    }
}
