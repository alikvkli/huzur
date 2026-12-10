import Foundation

/// Yayındaki dini günler (sözleşme §10.1).
public struct DaysBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.days

    public struct Item: Decodable, Sendable, Hashable {
        public enum DayType: String, Sendable, Hashable {
            case kandil, bayram, gun
        }

        public let id: String
        public let name: String
        public let kind: DayType
        public let date: CivilDate
        public let endDate: CivilDate?
        public let greetingCategory: String?

        init(id: String, name: String, kind: DayType, date: CivilDate, endDate: CivilDate? = nil, greetingCategory: String? = nil) {
            self.id = id
            self.name = name
            self.kind = kind
            self.date = date
            self.endDate = endDate
            self.greetingCategory = greetingCategory
        }

        private enum CodingKeys: String, CodingKey { case id, name, type, date, endDate, greetingCategory, reviewed }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decodeNonBlankString(forKey: .id)
            name = try c.decodeNonBlankString(forKey: .name)
            guard name.count <= 60, try c.decodeIfPresent(Bool.self, forKey: .reviewed) != false else {
                throw RemoteBundleValidationError("Dini gün adı veya onayı geçersiz")
            }
            kind = DayType(rawValue: try c.decode(String.self, forKey: .type)) ?? .gun
            date = try c.decodeCalendarDay(forKey: .date)
            if let rawEnd = try c.decodeIfPresent(String.self, forKey: .endDate) {
                guard let end = CivilDate(strictISO: rawEnd), (0..<7).contains(date.days(to: end)) else {
                    throw RemoteBundleValidationError("Dini gün aralığı geçersiz")
                }
                endDate = end
            } else {
                endDate = nil
            }
            greetingCategory = try c.decodeIfPresent(String.self, forKey: .greetingCategory)
        }
    }

    public let items: [Item]

    private enum CodingKeys: String, CodingKey { case items }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        var ids = Set<String>()
        items = try c.decode([LossyElement<Item>].self, forKey: .items)
            .compactMap(\.value)
            .filter { ids.insert($0.id).inserted }
    }
}
