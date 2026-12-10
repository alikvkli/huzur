import Foundation

public struct RamadanCopy: Sendable, Hashable {
    private let copy: RemoteCopy

    public init(bundle: CopyBundle? = nil) {
        copy = RemoteCopy(bundle: bundle)
    }

    public static let shipped = RamadanCopy()

    public func targetLabel(_ kind: RamadanTargetKind) -> String {
        switch kind {
        case .iftar: copy.string("İftar", default: String(localized: "İftar"))
        case .sahur: copy.string("Sahur sonu", default: String(localized: "Sahur sonu"))
        }
    }

    public func dayLine(_ day: Int) -> String? {
        copy.string("Ramazan'ın %lld. günü", arguments: [.integer(day)],
                    default: String(localized: "Ramazan'ın \(day). günü"))
    }

    public var bayramGreeting: String? {
        copy.string("Ramazan bayramınız mübarek olsun", default: String(localized: "Ramazan bayramınız mübarek olsun"))
    }

    public func specialDayLine(_ day: RamadanSpecialDay) -> String? {
        switch day {
        case .kadirGecesi: copy.string("Bu akşam Kadir Gecesi", default: String(localized: "Bu akşam Kadir Gecesi"))
        case .arife: copy.string("Ramazan bayramı arifesi", default: String(localized: "Ramazan bayramı arifesi"))
        }
    }

    public func iftarNotification(place: String) -> (title: String, body: String) {
        (copy.string("İftar vakti", default: String(localized: "İftar vakti")), place)
    }

    public func imsakNotification(place: String, clock: String) -> (title: String, body: String) {
        (
            copy.string("İmsak vakti", default: String(localized: "İmsak vakti")),
            copy.string("Sahur sona erdi · %@", arguments: [.text(clock)],
                        default: String(localized: "Sahur sona erdi · \(clock)"))
        )
    }

    public func sahurReminder(minutes: Int, clock: String) -> (title: String, body: String) {
        let imsak = copy.string("İmsak", default: Prayer.imsak.displayName)
        return (
            copy.string("Sahur için %lld dakika kaldı", arguments: [.integer(minutes)],
                        default: String(localized: "Sahur için \(minutes) dakika kaldı")),
            copy.string("%@ %@", arguments: [.text(imsak), .text(clock)], default: String(localized: "\(imsak) \(clock)"))
        )
    }
}
