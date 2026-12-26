import VakitKit

/// İbadet sekmesinin bölümleri; her biri aynı zamanda açtığı ekrandır. Sıra sabittir (IB-FR-004).
enum WorshipRoute: String, Hashable, CaseIterable {
    case prayer, fasting, hatim, dhikr
}

extension AppModel {
    /// Panelde ve Ayarlar'da açık olan bölümler (IB-FR-002, 004).
    var worshipSections: [WorshipRoute] {
        WorshipRoute.allCases.filter { route in
            switch route {
            case .prayer: remote.flags.tracking && tracking.enabled
            case .fasting: isFastingAvailable
            case .hatim: isHatimAvailable
            case .dhikr: remote.flags.dhikr
            }
        }
    }

    /// Ramazan'da mukabele, diğer günlerde kişisel hatim; yoksa öteki (IB-FR-014).
    func featuredHatim(isRamadan: Bool) -> Hatim? {
        let active = hatim.active.filter { !$0.isRamadan || isRamadanFeatureAvailable }
        return active.first { $0.isRamadan == isRamadan } ?? active.first
    }
}
