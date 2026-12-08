import Foundation

/// Ramazan metinleri ve ilmi onay (#39) kapısı. Onaylanmamış dini metin yerine nötr metin döner. (RM-FR-050, RM-FR-051, AC-9)
///
/// Ton UX-FR-040'a uyar: sakin, cümle düzeninde, ünlemsiz ve emojisiz.
public struct RamadanCopy: Sendable, Hashable {
    /// Dini hassasiyet taşıyan, onaya bağlı metin grupları. (RM-FR-050)
    public enum Key: String, Sendable, Hashable, CaseIterable {
        /// "Sahur sonu", "Sahur sona erdi", "Sahur için N dakika kaldı": İmsak ile sahur bitişinin eşitlenmesi.
        case sahurEndsAtImsak
        /// "Ramazan bayramınız mübarek olsun".
        case bayramGreeting
        /// "Ramazan'ın N. günü".
        case dayOrdinal
        /// Kadir Gecesi, arife ve bayram bilgi satırları ve Kadir Gecesi'nin 27. geceye sabitlenmesi. (RM-FR-040)
        case specialDays
    }

    public let reviewedKeys: Set<Key>

    public init(reviewedKeys: Set<Key>) {
        self.reviewedKeys = reviewedKeys
    }

    /// Uygulamayla gelen onay durumu. #39 onayı gelince ilgili anahtar buraya eklenir.
    public static let shipped = RamadanCopy(reviewedKeys: [])

    public func isReviewed(_ key: Key) -> Bool { reviewedKeys.contains(key) }

    // MARK: Geri sayım etiketleri

    /// Kahraman alanı ve widget başlığı: "İftar" ya da "Sahur sonu" (onaysızken "İmsak").
    public func targetLabel(_ kind: RamadanTargetKind) -> String {
        switch kind {
        case .iftar: "İftar"
        case .sahur: isReviewed(.sahurEndsAtImsak) ? "Sahur sonu" : Prayer.imsak.displayName
        }
    }

    /// "Ramazan'ın 12. günü"; onaysızken `nil` (gösterilmez).
    public func dayLine(_ day: Int) -> String? {
        isReviewed(.dayOrdinal) ? "Ramazan'ın \(day). günü" : nil
    }

    /// Son günün iftarından sonraki tebrik; onaysızken `nil`. (RM-FR-020)
    public var bayramGreeting: String? {
        isReviewed(.bayramGreeting) ? "Ramazan bayramınız mübarek olsun" : nil
    }

    /// Özel gün bilgi satırı; onaysızken `nil`. (RM-FR-040)
    public func specialDayLine(_ day: RamadanSpecialDay) -> String? {
        guard isReviewed(.specialDays) else { return nil }
        return switch day {
        case .kadirGecesi: "Bu akşam Kadir Gecesi"
        case .arife: "Ramazan bayramı arifesi"
        }
    }

    // MARK: Bildirimler (RM-FR-030…032)

    /// Akşam bildirimi Ramazan'da: "İftar vakti" · "İstanbul · 18:42".
    public func iftarNotification(place: String) -> (title: String, body: String) {
        ("İftar vakti", place)
    }

    /// İmsak bildirimi Ramazan'da: "İmsak vakti" · "Sahur sona erdi · 05:12". Onaysızken nötr gövde.
    public func imsakNotification(place: String, clock: String) -> (title: String, body: String) {
        if isReviewed(.sahurEndsAtImsak) {
            return ("İmsak vakti", "Sahur sona erdi · \(clock)")
        }
        return ("İmsak vakti", place)
    }

    /// Sahur hatırlatması: "Sahur için 45 dakika kaldı" · "İmsak 05:12". Onaysızken "İmsak vaktine 45 dakika kaldı".
    public func sahurReminder(minutes: Int, clock: String) -> (title: String, body: String) {
        let body = "\(Prayer.imsak.displayName) \(clock)"
        if isReviewed(.sahurEndsAtImsak) {
            return ("Sahur için \(minutes) dakika kaldı", body)
        }
        return ("\(Prayer.imsak.displayName) vaktine \(minutes) dakika kaldı", body)
    }
}
