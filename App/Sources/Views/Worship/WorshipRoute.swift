import VakitKit

/// İbadet sekmesinin bölümleri; her biri aynı zamanda açtığı ekrandır. Sıra sabittir (IB-FR-004).
enum WorshipRoute: Hashable {
    case prayer, fasting, hatim, dhikr
    /// Bir hatim grubunun ekranı; bölüm değildir.
    case group(String)

    static let sections: [WorshipRoute] = [.prayer, .fasting, .hatim, .dhikr]

    var name: String {
        switch self {
        case .prayer: "prayer"
        case .fasting: "fasting"
        case .hatim: "hatim"
        case .dhikr: "dhikr"
        case .group: "group"
        }
    }
}

extension AppModel {
    /// Panelde ve Ayarlar'da açık olan bölümler (IB-FR-002, 004).
    var worshipSections: [WorshipRoute] {
        WorshipRoute.sections.filter { route in
            switch route {
            case .prayer: remote.flags.tracking && tracking.enabled
            case .fasting: isFastingAvailable
            case .hatim: isHatimAvailable
            case .dhikr: remote.flags.dhikr
            case .group: false
            }
        }
    }

    func canOpen(_ route: WorshipRoute) -> Bool {
        if case .group(let id) = route { return isHatimGroupAvailable && hatimGroups.group(id) != nil }
        return worshipSections.contains(route)
    }

    /// Ramazan'da mukabele, diğer günlerde kişisel hatim; yoksa öteki (IB-FR-014).
    func featuredHatim(isRamadan: Bool) -> Hatim? {
        let active = hatim.active.filter { !$0.isRamadan || isRamadanFeatureAvailable }
        return active.first { $0.isRamadan == isRamadan } ?? active.first
    }
}
