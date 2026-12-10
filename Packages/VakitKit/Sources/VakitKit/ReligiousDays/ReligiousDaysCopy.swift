import Foundation

public struct ReligiousDaysCopy: Sendable {
    private let copy: RemoteCopy

    public init(bundle: CopyBundle? = nil) {
        copy = RemoteCopy(bundle: bundle)
    }

    public static let shipped = ReligiousDaysCopy()

    var notificationTitle: String {
        copy.string("Dini günler", default: String(localized: "Dini günler"))
    }

    func notificationBody(for entry: ReligiousDaysCalendar.Entry) -> String {
        let name = entry.item.name
        let message: LocalizedStringResource = switch entry.item.kind {
        case .kandil: "Bu gece \(name). Hayırlı kandiller."
        case .bayram: "\(name) mübarek olsun."
        case .gun: "Bugün \(name)."
        }
        return copy.string(message.key, arguments: [.text(name)], default: String(localized: message))
    }
}
