import Foundation

/// Plaka koduna göre şehir merkezi koordinat düzeltmesi. (RC-FR-036)
public struct CityOverride: Sendable, Hashable, Decodable {
    public static let plateCodeRange = 1...81
    public static let latitudeRange = 35.5...42.5
    public static let longitudeRange = 25.5...45.0
    public static let elevationRange = -50.0...5000.0

    public let plateCode: Int
    public let coordinates: Coordinates

    private enum CodingKeys: String, CodingKey { case plateCode, latitude, longitude, elevation }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        plateCode = try c.decode(Int.self, forKey: .plateCode)
        let latitude = try c.decode(Double.self, forKey: .latitude)
        let longitude = try c.decode(Double.self, forKey: .longitude)
        let elevation = try c.decode(Double.self, forKey: .elevation)
        guard Self.plateCodeRange.contains(plateCode),
              Self.latitudeRange.contains(latitude),
              Self.longitudeRange.contains(longitude),
              Self.elevationRange.contains(elevation)
        else { throw RemoteBundleValidationError("Şehir düzeltmesi aralık dışında") }
        coordinates = Coordinates(latitude: latitude, longitude: longitude, elevation: elevation)
    }
}

/// `cities` paketi (sözleşme §3.2). Aralık dışı kayıtlar atlanır. (RC-FR-036, RC-AC-10)
public struct CitiesBundle: RemoteBundle, Hashable {
    public static let kind = BundleKind.cities

    public struct Item: Sendable, Hashable, Decodable, Identifiable {
        public let plateCode: Int
        public let name: String
        public let featured: Bool
        public let coordinates: Coordinates
        public var id: Int { plateCode }

        private enum CodingKeys: String, CodingKey { case name, featured }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let location = try CityOverride(from: decoder)
            plateCode = location.plateCode
            coordinates = location.coordinates
            name = try c.decodeNonBlankString(forKey: .name)
            featured = try c.decode(Bool.self, forKey: .featured)
        }
    }

    public let items: [Item]
    public let overrides: [CityOverride]

    private enum CodingKeys: String, CodingKey { case items, overrides }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if c.contains(.items) {
            items = try c.decode([Item].self, forKey: .items)
            guard Set(items.map(\.plateCode)) == Set(CityOverride.plateCodeRange), items.count == 81 else {
                throw RemoteBundleValidationError("Şehir paketi 81 benzersiz il içermeli")
            }
            overrides = []
        } else {
            items = []
            overrides = try c.decode([LossyElement<CityOverride>].self, forKey: .overrides).compactMap(\.value)
        }
    }
}

/// Etkin şehir düzeltmeleri. Vakit hesabı bunu bilmez; App, seçili şehrin koordinatını buradan geçirir. (RC-FR-024, 036)
public struct CityOverrides: Sendable, Hashable {
    public static let none = CityOverrides(bundle: nil)

    private let byPlate: [Int: Coordinates]

    public init(bundle: CitiesBundle?) {
        var map: [Int: Coordinates] = [:]
        for item in bundle?.overrides ?? [] where map[item.plateCode] == nil {
            map[item.plateCode] = item.coordinates
        }
        for item in bundle?.items ?? [] { map[item.plateCode] = item.coordinates }
        byPlate = map
    }

    /// Düzeltmesi olan plaka kodları (artan).
    public var plateCodes: [Int] { byPlate.keys.sorted() }

    public func coordinates(forPlate plateCode: Int) -> Coordinates? { byPlate[plateCode] }

    public func affects(plateCode: Int) -> Bool { byPlate[plateCode] != nil }

    /// Plakanın düzeltmesi varsa onu, yoksa verilen koordinatı döner.
    public func apply(to coordinates: Coordinates, plateCode: Int) -> Coordinates {
        byPlate[plateCode] ?? coordinates
    }
}
