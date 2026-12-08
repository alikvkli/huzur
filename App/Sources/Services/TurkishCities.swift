import CoreLocation
import Foundation
import HuzurKit

public struct TurkishCity: Identifiable, Sendable, Hashable {
    public let plateCode: Int
    public let name: String
    public let latitude: Double
    public let longitude: Double
    public let isFeatured: Bool

    public var id: Int { plateCode }

    /// Uygulamaya gömülü il merkezi koordinatı (uzak düzeltmeden önce).
    public var baseCoordinates: Coordinates {
        Coordinates(latitude: latitude, longitude: longitude, elevation: 0)
    }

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
    public static func city(plateCode: Int) -> TurkishCity? {
        all.first { $0.plateCode == plateCode }
    }

    /// Türkiye'nin 81 il merkezi. Büyükşehirler `isFeatured: true` ile işaretlidir.
    public static let all: [TurkishCity] = [
        TurkishCity(plateCode: 34, name: "İstanbul", latitude: 41.0082, longitude: 28.9784, isFeatured: true),
        TurkishCity(plateCode: 6, name: "Ankara", latitude: 39.9334, longitude: 32.8597, isFeatured: true),
        TurkishCity(plateCode: 35, name: "İzmir", latitude: 38.4237, longitude: 27.1428, isFeatured: true),
        TurkishCity(plateCode: 16, name: "Bursa", latitude: 40.1885, longitude: 29.0610, isFeatured: true),
        TurkishCity(plateCode: 7, name: "Antalya", latitude: 36.8969, longitude: 30.7133, isFeatured: true),
        TurkishCity(plateCode: 42, name: "Konya", latitude: 37.8746, longitude: 32.4932, isFeatured: true),
        TurkishCity(plateCode: 1, name: "Adana", latitude: 37.0000, longitude: 35.3213, isFeatured: true),
        TurkishCity(plateCode: 63, name: "Şanlıurfa", latitude: 37.1591, longitude: 38.7969, isFeatured: true),
        TurkishCity(plateCode: 27, name: "Gaziantep", latitude: 37.0662, longitude: 37.3833, isFeatured: true),
        TurkishCity(plateCode: 41, name: "Kocaeli", latitude: 40.8533, longitude: 29.8815, isFeatured: true),
        TurkishCity(plateCode: 33, name: "Mersin", latitude: 36.8121, longitude: 34.6415, isFeatured: true),
        TurkishCity(plateCode: 21, name: "Diyarbakır", latitude: 37.9144, longitude: 40.2306, isFeatured: true),
        TurkishCity(plateCode: 31, name: "Hatay", latitude: 36.2021, longitude: 36.1600, isFeatured: true),
        TurkishCity(plateCode: 45, name: "Manisa", latitude: 38.6191, longitude: 27.4289, isFeatured: true),
        TurkishCity(plateCode: 38, name: "Kayseri", latitude: 38.7312, longitude: 35.4787, isFeatured: true),
        TurkishCity(plateCode: 55, name: "Samsun", latitude: 41.2867, longitude: 36.3300, isFeatured: true),
        TurkishCity(plateCode: 10, name: "Balıkesir", latitude: 39.6484, longitude: 27.8826, isFeatured: false),
        TurkishCity(plateCode: 46, name: "Kahramanmaraş", latitude: 37.5858, longitude: 36.9371, isFeatured: false),
        TurkishCity(plateCode: 65, name: "Van", latitude: 38.4891, longitude: 43.4089, isFeatured: false),
        TurkishCity(plateCode: 9, name: "Aydın", latitude: 37.8560, longitude: 27.8416, isFeatured: false),
        TurkishCity(plateCode: 20, name: "Denizli", latitude: 37.7765, longitude: 29.0864, isFeatured: false),
        TurkishCity(plateCode: 54, name: "Sakarya", latitude: 40.7569, longitude: 30.3783, isFeatured: false),
        TurkishCity(plateCode: 59, name: "Tekirdağ", latitude: 40.9833, longitude: 27.5167, isFeatured: false),
        TurkishCity(plateCode: 48, name: "Muğla", latitude: 37.2153, longitude: 28.3636, isFeatured: false),
        TurkishCity(plateCode: 26, name: "Eskişehir", latitude: 39.7767, longitude: 30.5206, isFeatured: false),
        TurkishCity(plateCode: 47, name: "Mardin", latitude: 37.3212, longitude: 40.7245, isFeatured: false),
        TurkishCity(plateCode: 44, name: "Malatya", latitude: 38.3552, longitude: 38.3095, isFeatured: false),
        TurkishCity(plateCode: 61, name: "Trabzon", latitude: 41.0027, longitude: 39.7168, isFeatured: true),
        TurkishCity(plateCode: 25, name: "Erzurum", latitude: 39.9043, longitude: 41.2679, isFeatured: true),
        TurkishCity(plateCode: 52, name: "Ordu", latitude: 40.9839, longitude: 37.8764, isFeatured: false),
        TurkishCity(plateCode: 3, name: "Afyonkarahisar", latitude: 38.7507, longitude: 30.5567, isFeatured: false),
        TurkishCity(plateCode: 58, name: "Sivas", latitude: 39.7477, longitude: 37.0179, isFeatured: false),
        TurkishCity(plateCode: 2, name: "Adıyaman", latitude: 37.7648, longitude: 38.2786, isFeatured: false),
        TurkishCity(plateCode: 72, name: "Batman", latitude: 37.8812, longitude: 41.1351, isFeatured: false),
        TurkishCity(plateCode: 60, name: "Tokat", latitude: 40.3167, longitude: 36.5500, isFeatured: false),
        TurkishCity(plateCode: 23, name: "Elazığ", latitude: 38.6810, longitude: 39.2264, isFeatured: false),
        TurkishCity(plateCode: 67, name: "Zonguldak", latitude: 41.4564, longitude: 31.7987, isFeatured: false),
        TurkishCity(plateCode: 43, name: "Kütahya", latitude: 39.4167, longitude: 29.9833, isFeatured: false),
        TurkishCity(plateCode: 80, name: "Osmaniye", latitude: 37.0742, longitude: 36.2478, isFeatured: false),
        TurkishCity(plateCode: 17, name: "Çanakkale", latitude: 40.1553, longitude: 26.4142, isFeatured: false),
        TurkishCity(plateCode: 73, name: "Şırnak", latitude: 37.5164, longitude: 42.4611, isFeatured: false),
        TurkishCity(plateCode: 19, name: "Çorum", latitude: 40.5506, longitude: 34.9556, isFeatured: false),
        TurkishCity(plateCode: 4, name: "Ağrı", latitude: 39.7191, longitude: 43.0503, isFeatured: false),
        TurkishCity(plateCode: 28, name: "Giresun", latitude: 40.9128, longitude: 38.3895, isFeatured: false),
        TurkishCity(plateCode: 32, name: "Isparta", latitude: 37.7648, longitude: 30.5566, isFeatured: false),
        TurkishCity(plateCode: 68, name: "Aksaray", latitude: 38.3687, longitude: 34.0370, isFeatured: false),
        TurkishCity(plateCode: 66, name: "Yozgat", latitude: 39.8181, longitude: 34.8147, isFeatured: false),
        TurkishCity(plateCode: 22, name: "Edirne", latitude: 41.6818, longitude: 26.5623, isFeatured: false),
        TurkishCity(plateCode: 81, name: "Düzce", latitude: 40.8438, longitude: 31.1565, isFeatured: false),
        TurkishCity(plateCode: 49, name: "Muş", latitude: 38.7432, longitude: 41.5064, isFeatured: false),
        TurkishCity(plateCode: 37, name: "Kastamonu", latitude: 41.3887, longitude: 33.7827, isFeatured: false),
        TurkishCity(plateCode: 39, name: "Kırklareli", latitude: 41.7333, longitude: 27.2167, isFeatured: false),
        TurkishCity(plateCode: 64, name: "Uşak", latitude: 38.6823, longitude: 29.4082, isFeatured: false),
        TurkishCity(plateCode: 51, name: "Niğde", latitude: 37.9667, longitude: 34.6833, isFeatured: false),
        TurkishCity(plateCode: 13, name: "Bitlis", latitude: 38.4000, longitude: 42.1167, isFeatured: false),
        TurkishCity(plateCode: 53, name: "Rize", latitude: 41.0201, longitude: 40.5234, isFeatured: false),
        TurkishCity(plateCode: 5, name: "Amasya", latitude: 40.6499, longitude: 35.8353, isFeatured: false),
        TurkishCity(plateCode: 56, name: "Siirt", latitude: 37.9333, longitude: 41.9500, isFeatured: false),
        TurkishCity(plateCode: 14, name: "Bolu", latitude: 40.7392, longitude: 31.6089, isFeatured: false),
        TurkishCity(plateCode: 50, name: "Nevşehir", latitude: 38.6939, longitude: 34.6857, isFeatured: false),
        TurkishCity(plateCode: 77, name: "Yalova", latitude: 40.6500, longitude: 29.2667, isFeatured: false),
        TurkishCity(plateCode: 12, name: "Bingöl", latitude: 38.8855, longitude: 40.4966, isFeatured: false),
        TurkishCity(plateCode: 71, name: "Kırıkkale", latitude: 39.8468, longitude: 33.5153, isFeatured: false),
        TurkishCity(plateCode: 30, name: "Hakkâri", latitude: 37.5833, longitude: 43.7333, isFeatured: false),
        TurkishCity(plateCode: 15, name: "Burdur", latitude: 37.7203, longitude: 30.2906, isFeatured: false),
        TurkishCity(plateCode: 36, name: "Kars", latitude: 40.6013, longitude: 43.0975, isFeatured: false),
        TurkishCity(plateCode: 70, name: "Karaman", latitude: 37.1759, longitude: 33.2287, isFeatured: false),
        TurkishCity(plateCode: 78, name: "Karabük", latitude: 41.2061, longitude: 32.6204, isFeatured: false),
        TurkishCity(plateCode: 40, name: "Kırşehir", latitude: 39.1425, longitude: 34.1709, isFeatured: false),
        TurkishCity(plateCode: 24, name: "Erzincan", latitude: 39.7500, longitude: 39.5000, isFeatured: false),
        TurkishCity(plateCode: 11, name: "Bilecik", latitude: 40.1451, longitude: 29.9799, isFeatured: false),
        TurkishCity(plateCode: 57, name: "Sinop", latitude: 42.0231, longitude: 35.1531, isFeatured: false),
        TurkishCity(plateCode: 76, name: "Iğdır", latitude: 39.9167, longitude: 44.0333, isFeatured: false),
        TurkishCity(plateCode: 74, name: "Bartın", latitude: 41.6344, longitude: 32.3375, isFeatured: false),
        TurkishCity(plateCode: 18, name: "Çankırı", latitude: 40.6013, longitude: 33.6134, isFeatured: false),
        TurkishCity(plateCode: 8, name: "Artvin", latitude: 41.1828, longitude: 41.8183, isFeatured: false),
        TurkishCity(plateCode: 29, name: "Gümüşhane", latitude: 40.4603, longitude: 39.4814, isFeatured: false),
        TurkishCity(plateCode: 79, name: "Kilis", latitude: 36.7184, longitude: 37.1212, isFeatured: false),
        TurkishCity(plateCode: 75, name: "Ardahan", latitude: 41.1105, longitude: 42.7022, isFeatured: false),
        TurkishCity(plateCode: 62, name: "Tunceli", latitude: 39.1079, longitude: 39.5401, isFeatured: false),
        TurkishCity(plateCode: 69, name: "Bayburt", latitude: 40.2552, longitude: 40.2249, isFeatured: false),
    ]

    public static var featured: [TurkishCity] {
        all.filter(\.isFeatured)
    }

    public static var sortedAlphabetically: [TurkishCity] {
        let locale = Locale(identifier: "tr_TR")
        return all.sorted { $0.name.compare($1.name, locale: locale) == .orderedAscending }
    }

    public static func search(_ query: String) -> [TurkishCity] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return sortedAlphabetically }
        let normalizedQuery = normalizeTurkish(trimmed)
        return sortedAlphabetically.filter { city in
            normalizeTurkish(city.name).contains(normalizedQuery)
                || String(city.plateCode) == trimmed
        }
    }

    /// FR-012 & NFR-001: Ağ bağlantısı kullanmadan cihaz üzerinde en yakın il adını bulur.
    public static func offlineLocationName(for location: CLLocation) -> String {
        var nearestCity: TurkishCity?
        var nearestDistance = CLLocationDistance.greatestFiniteMagnitude
        for city in all {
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
