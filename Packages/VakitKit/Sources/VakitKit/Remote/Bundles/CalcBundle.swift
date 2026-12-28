import Foundation

public struct CalcBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.calc

    public struct Method: Decodable, Sendable, Hashable {
        public let id: CalculationMethod
        public let name: String
        public let fajrAngle: Double
        public let ishaAngle: Double?
        public let ishaInterval: Int?
        public let temkin: [String: Int]

        var isValid: Bool {
            !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && (10...20).contains(fajrAngle)
                && (ishaAngle.map { (10...20).contains($0) } ?? (ishaInterval != nil))
                && (ishaInterval.map { (1...1440).contains($0) } ?? true)
                && Set(temkin.keys) == Set(Prayer.allCases.map(\.rawValue))
                && temkin.values.allSatisfy { (-10...10).contains($0) }
        }

        var parameters: CalculationParameters {
            CalculationParameters(
                fajrAngle: fajrAngle,
                ishaAngle: ishaAngle ?? 0,
                ishaInterval: ishaInterval,
                temkin: Dictionary(uniqueKeysWithValues: Prayer.allCases.compactMap { prayer in
                    temkin[prayer.rawValue].flatMap { $0 == 0 ? nil : (prayer, $0) }
                }),
                solarEphemeris: id == .diyanet ? .dailyAtMidnightUT : .perPrayer,
                usesElevation: id != .diyanet
            )
        }
    }

    public struct Defaults: Decodable, Sendable, Hashable {
        public let method: CalculationMethod
        public let asr: AsrMethod
        public let verseTime: TimeOfDay
        public let hadithTime: TimeOfDay
        public let hijriOffset: Int

        private enum CodingKeys: String, CodingKey { case method, asr, verseTime, hadithTime, hijriOffset }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            method = try c.decode(CalculationMethod.self, forKey: .method)
            asr = try c.decode(AsrMethod.self, forKey: .asr)
            func time(_ key: CodingKeys) throws -> TimeOfDay {
                let raw = try c.decode(String.self, forKey: key)
                let parts = raw.split(separator: ":", omittingEmptySubsequences: false)
                guard parts.count == 2, parts.allSatisfy({ $0.count == 2 }),
                      let hour = Int(parts[0]), (0...23).contains(hour),
                      let minute = Int(parts[1]), (0...59).contains(minute)
                else { throw RemoteBundleValidationError("Geçersiz bildirim saati") }
                return TimeOfDay(hour: hour, minute: minute)
            }
            verseTime = try time(.verseTime)
            hadithTime = try time(.hadithTime)
            let offset = (try? c.decode(Int.self, forKey: .hijriOffset)) ?? 0
            hijriOffset = (-2...2).contains(offset) ? offset : 0
        }
    }

    private struct Durations: Decodable {
        let afterSunrise: Int
        let beforeNoon: Int
        let beforeSunset: Int
    }

    public let methods: [Method]
    public let kerahat: KerahatConfiguration
    public let defaults: Defaults
    public let reminderOptions: [Int]
    public let sahurReminderOptions: [Int]

    private enum CodingKeys: String, CodingKey { case methods, kerahat, defaults, reminderOptions, sahurReminderOptions }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        methods = try c.decode([Method].self, forKey: .methods)
        defaults = try c.decode(Defaults.self, forKey: .defaults)
        let durations = try c.decode(Durations.self, forKey: .kerahat)
        let minutes = [durations.afterSunrise, durations.beforeNoon, durations.beforeSunset]
        kerahat = KerahatConfiguration(afterSunriseMinutes: durations.afterSunrise,
                                      beforeNoonMinutes: durations.beforeNoon,
                                      beforeSunsetMinutes: durations.beforeSunset)
        reminderOptions = try c.decode([Int].self, forKey: .reminderOptions)
        sahurReminderOptions = try c.decode([Int].self, forKey: .sahurReminderOptions)
        guard methods.allSatisfy(\.isValid),
              Set(methods.map(\.id)).count == methods.count,
              methods.contains(where: { $0.id == defaults.method }),
              minutes.allSatisfy({ (0...60).contains($0) }),
              Self.validOptions(reminderOptions), Self.validOptions(sahurReminderOptions)
        else { throw RemoteBundleValidationError("Geçersiz hesaplama ayarları") }
    }

    public func parameters(for method: CalculationMethod) -> CalculationParameters? {
        methods.first { $0.id == method }?.parameters
    }

    private static func validOptions(_ options: [Int]) -> Bool {
        options.contains(0) && Set(options).count == options.count && options.allSatisfy { (0...1440).contains($0) }
    }
}
