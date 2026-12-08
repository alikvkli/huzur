import Foundation

public struct Coordinates: Codable, Sendable, Hashable {
    public var latitude: Double
    public var longitude: Double
    /// Metre; gün doğumu/batımı ufuk açısını düzeltmek için.
    public var elevation: Double

    public init(latitude: Double, longitude: Double, elevation: Double = 0) {
        self.latitude = latitude
        self.longitude = longitude
        self.elevation = elevation
    }
}

/// Bir günün vakitleri.
public struct DayPrayerTimes: Sendable, Hashable {
    /// Saat dilimindeki günün başlangıcı.
    public let day: Date
    public let times: [Prayer: Date]

    /// `times` altı vaktin hepsini içermelidir.
    public init(day: Date, times: [Prayer: Date]) {
        precondition(Prayer.allCases.allSatisfy { times[$0] != nil })
        self.day = day
        self.times = times
    }

    public subscript(prayer: Prayer) -> Date { times[prayer]! }

    public var ordered: [(prayer: Prayer, date: Date)] {
        Prayer.allCases.map { ($0, times[$0]!) }
    }
}

/// Cihaz üzerinde namaz vakti hesabı. (FR-001…FR-005)
public struct PrayerTimeCalculator: Sendable {
    public var coordinates: Coordinates
    public var parameters: CalculationParameters
    public var asrMethod: AsrMethod
    /// Kullanıcı düzeltmeleri, dakika (±30). (FR-003)
    public var adjustments: [Prayer: Int]
    public var timeZone: TimeZone

    /// Kutup bölgelerinde güneş doğmuyor/batmıyorsa kullanılacak en yakın enlem.
    static let polarFallbackLatitude = 65.0
    /// Yüksek enlemlerde yaz alacakaranlığı gece yarısına uzadığında 1/7 kuralının devreye girdiği enlem eşiği.
    static let highLatitudeThreshold = 45.0

    public init(
        coordinates: Coordinates,
        parameters: CalculationParameters = CalculationMethod.diyanet.parameters,
        asrMethod: AsrMethod = .standard,
        adjustments: [Prayer: Int] = [:],
        timeZone: TimeZone
    ) {
        self.coordinates = coordinates
        self.parameters = parameters
        self.asrMethod = asrMethod
        self.adjustments = adjustments
        self.timeZone = timeZone
    }

    public func times(on date: Date) -> DayPrayerTimes {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let ymd = calendar.dateComponents([.year, .month, .day], from: date)
        let (year, month, day) = (ymd.year!, ymd.month!, ymd.day!)

        var solar = solarHours(
            year: year, month: month, day: day,
            latitude: coordinates.latitude,
            elevation: coordinates.elevation
        )
        if let sr = solar[.gunes], let ss = solar[.aksam], (ss - sr) >= 1.0 {
            // Normal gün doğumu ve batımı mevcut.
        } else {
            // FR-004: kutup günü/gecesi — en yakın enlem yöntemi.
            let lat = coordinates.latitude.sign == .minus ? -Self.polarFallbackLatitude : Self.polarFallbackLatitude
            solar = solarHours(year: year, month: month, day: day, latitude: lat, elevation: 0)
        }

        let sunrise = solar[.gunes]!
        let sunset = solar[.aksam]!
        let night = 24 - (sunset - sunrise)
        let maxHighLatTwilight = night / 7
        let isHighLatitude = abs(coordinates.latitude) >= Self.highLatitudeThreshold
        var hours: [Prayer: Double] = [:]
        hours[.gunes] = sunrise
        hours[.ogle] = solar[.ogle]!
        hours[.ikindi] = solar[.ikindi] ?? (solar[.ogle]! + sunset) / 2
        hours[.aksam] = sunset
        // FR-004: güneş açıya ulaşmıyorsa veya yüksek enlemde 1/7 sınırını aşıyorsa gecenin yedide biri kuralı.
        if let imsak = solar[.imsak], !isHighLatitude || (sunrise - imsak) <= maxHighLatTwilight {
            hours[.imsak] = imsak
        } else {
            hours[.imsak] = sunrise - maxHighLatTwilight
        }
        if let interval = parameters.ishaInterval {
            hours[.yatsi] = sunset + Double(interval) / 60
        } else if let yatsi = solar[.yatsi], !isHighLatitude || (yatsi - sunset) <= maxHighLatTwilight {
            hours[.yatsi] = yatsi
        } else {
            hours[.yatsi] = sunset + maxHighLatTwilight
        }

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let utcMidnight = utc.date(from: DateComponents(year: year, month: month, day: day))!
        let dayStart = calendar.startOfDay(for: date)

        var result: [Prayer: Date] = [:]
        for prayer in Prayer.allCases {
            let utcHours = hours[prayer]! - coordinates.longitude / 15
            let offsetMinutes = (parameters.temkin[prayer] ?? 0) + (adjustments[prayer] ?? 0)
            let raw = utcMidnight.addingTimeInterval(utcHours * 3600 + Double(offsetMinutes) * 60)
            result[prayer] = Self.roundedToMinute(raw)
        }
        return DayPrayerTimes(day: dayStart, times: result)
    }

    /// FR-005: en yakın dakikaya yuvarla (30 sn ve üstü yukarı).
    static func roundedToMinute(_ date: Date) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60 + 0.5).rounded(.down) * 60)
    }

    // MARK: - Astronomi (yerel güneş saati, saat cinsinden)

    private func solarHours(year: Int, month: Int, day: Int, latitude lat: Double, elevation: Double) -> [Prayer: Double] {
        let jdMidnightUT = SolarPosition.julianDay(year: year, month: month, day: day)
        let jDate = jdMidnightUT - coordinates.longitude / (15 * 24)
        let riseAngle = 0.833 + 0.0347 * max(0, elevation).squareRoot()
        let dailySun = parameters.solarEphemeris == .dailyAtMidnightUT ? SolarPosition(julianDay: jdMidnightUT) : nil

        /// `t`: yerel güneş saatine göre gün kesri.
        func sun(_ t: Double) -> SolarPosition {
            dailySun ?? SolarPosition(julianDay: jDate + t)
        }
        func midDay(_ t: Double) -> Double {
            Angle.normalizeHour(12 - sun(t).equationOfTime)
        }
        func angleTime(_ angle: Double, _ t: Double, beforeNoon: Bool) -> Double? {
            let decl = sun(t).declination
            let x = (-Angle.sin(angle) - Angle.sin(decl) * Angle.sin(lat)) / (Angle.cos(decl) * Angle.cos(lat))
            guard abs(x) <= 1 else { return nil }
            let h = Angle.acos(x) / 15
            let noon = midDay(t)
            return beforeNoon ? noon - h : noon + h
        }
        func asrTime(_ t: Double) -> Double? {
            let decl = sun(t).declination
            let angle = -Angle.acot(asrMethod.shadowFactor + Angle.tan(abs(lat - decl)))
            return angleTime(angle, t, beforeNoon: false)
        }

        func pass(_ g: [Prayer: Double]) -> [Prayer: Double] {
            let raw: [Prayer: Double?] = [
                .imsak: angleTime(parameters.fajrAngle, g[.imsak]! / 24, beforeNoon: true),
                .gunes: angleTime(riseAngle, g[.gunes]! / 24, beforeNoon: true),
                .ogle: midDay(g[.ogle]! / 24),
                .ikindi: asrTime(g[.ikindi]! / 24),
                .aksam: angleTime(riseAngle, g[.aksam]! / 24, beforeNoon: false),
                .yatsi: angleTime(parameters.ishaAngle, g[.yatsi]! / 24, beforeNoon: false),
            ]
            return raw.compactMapValues { $0 }
        }

        let initial: [Prayer: Double] = [.imsak: 5, .gunes: 6, .ogle: 12, .ikindi: 13, .aksam: 18, .yatsi: 18]
        let first = pass(initial)
        // İkinci geçiş: deklinasyon/EqT'yi her vaktin kendi saatinde yeniden hesapla.
        var refined = initial
        for (p, v) in first { refined[p] = v }
        return pass(refined)
    }
}
