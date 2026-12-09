import CoreLocation
import Foundation
import HuzurKit

public typealias TurkishCity = CitiesBundle.Item

extension CitiesBundle.Item {
    public var latitude: Double { coordinates.latitude }
    public var longitude: Double { coordinates.longitude }
    public var baseCoordinates: Coordinates { coordinates }

    /// Listeden seçim: plaka kodu taşır, böylece uzak şehir düzeltmesi uygulanabilir (RC-FR-036).
    public var savedLocation: SavedLocation {
        SavedLocation(
            name: name,
            coordinates: baseCoordinates,
            timeZoneIdentifier: "Europe/Istanbul",
            plateCode: plateCode
        )
    }
}

public enum TurkishCities {
    public static let all = EffectiveRemoteConfig.embedded.cities?.items ?? []

    public static func city(plateCode: Int) -> TurkishCity? {
        all.first { $0.plateCode == plateCode }
    }

    public static func sortedAlphabetically(_ cities: [TurkishCity]) -> [TurkishCity] {
        let locale = Locale(identifier: "tr_TR")
        return cities.sorted { $0.name.compare($1.name, locale: locale) == .orderedAscending }
    }

    public static func search(_ query: String, cities: [TurkishCity]) -> [TurkishCity] {
        let sorted = sortedAlphabetically(cities)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return sorted }
        let normalizedQuery = normalizeTurkish(trimmed)
        return sorted.filter { city in
            normalizeTurkish(city.name).contains(normalizedQuery)
                || String(city.plateCode) == trimmed
        }
    }

    /// FR-012 & NFR-001: Ağ bağlantısı kullanmadan cihaz üzerinde en yakın il adını bulur.
    public static func offlineLocationName(for location: CLLocation, cities: [TurkishCity]) -> String {
        var nearestCity: TurkishCity?
        var nearestDistance = CLLocationDistance.greatestFiniteMagnitude
        for city in cities {
            let cityLoc = CLLocation(latitude: city.latitude, longitude: city.longitude)
            let distance = location.distance(from: cityLoc)
            if distance < nearestDistance {
                nearestDistance = distance
                nearestCity = city
            }
        }
        // 85 km içindeyse Türkiye il sınırları içindeki il adını döndür.
        if let nearestCity, nearestDistance <= 85_000 {
            return nearestCity.name
        }
        let latDir = location.coordinate.latitude >= 0 ? "K" : "G"
        let lonDir = location.coordinate.longitude >= 0 ? "D" : "B"
        return String(
            format: "%.2f°%@, %.2f°%@",
            abs(location.coordinate.latitude),
            latDir,
            abs(location.coordinate.longitude),
            lonDir
        )
    }

    private static func normalizeTurkish(_ value: String) -> String {
        value
            .lowercased(with: Locale(identifier: "tr_TR"))
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "tr_TR"))
            .replacingOccurrences(of: "ı", with: "i")
    }
}
