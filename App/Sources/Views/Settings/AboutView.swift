import VakitKit
import SwiftUI
import UIKit

/// Hakkında: uygulama kimliği, kaynak ve atıflar, gizlilik ve destek bağlantıları.
struct AboutView: View {
    private static let privacyURL = URL(string: "https://app.huzur.cloudkit.com.tr/gizlilik/")!
    private static let supportURL = URL(string: "https://app.huzur.cloudkit.com.tr/destek/")!

    var body: some View {
        Form {
            Section {
                identity
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }

            Section(PanelText.string("Kaynaklar ve atıflar")) {
                AttributionRow(
                    title: PanelText.string("Ayet mealleri"),
                    detail: PanelText.string("Elmalılı Hamdi Yazır, Hak Dini Kur’an Dili; günümüz Türkçesiyle sadeleştirilmiştir")
                )
                AttributionRow(
                    title: PanelText.string("Hadisler"),
                    detail: PanelText.string("Sahîh-i Buhârî, Sahîh-i Müslim, Câmi‘u’t-Tirmizî, Sünen-i Ebû Dâvûd ve Riyâzü’s-Sâlihîn")
                )
                AttributionRow(
                    title: PanelText.string("Ezan sesi"),
                    detail: PanelText.string("emrahddd, Freesound, CC0")
                )
            }

            Section {
                externalLink(PanelText.string("Gizlilik politikası"), destination: Self.privacyURL)
                externalLink(PanelText.string("Destek"), destination: Self.supportURL)
            }
        }
        .navigationTitle(PanelText.string("Hakkında"))
        .navigationBarTitleDisplayMode(.inline)
        .replayScreen("/settings/about")
    }

    private var identity: some View {
        VStack(spacing: 6) {
            if let icon = Self.appIcon {
                Image(uiImage: icon)
                    .resizable()
                    .frame(width: 80, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
            }
            Text(verbatim: "Vakit")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            Text(versionText)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("about.version")
            Text(PanelText.string("Konumunuz ve ibadet kayıtlarınız bu cihazda kalır."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    private func externalLink(_ title: String, destination: URL) -> some View {
        Link(destination: destination) {
            LabeledContent {
                Image(systemName: "arrow.up.right")
                    .imageScale(.small)
                    .accessibilityHidden(true)
            } label: {
                Text(title)
                    .foregroundStyle(.primary)
            }
        }
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return PanelText.string("Sürüm \(version) (\(build))", arguments: [.text(version), .text(build)])
    }

    /// Paket bilgisindeki ana ekran simgesi; bulunamazsa yalnızca ad gösterilir.
    private static var appIcon: UIImage? {
        let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any]
        let primary = icons?["CFBundlePrimaryIcon"] as? [String: Any]
        guard let name = (primary?["CFBundleIconFiles"] as? [String])?.last else { return nil }
        return UIImage(named: name)
    }
}

/// Tek bir kaynak/atıf satırı: başlık ve altında ikincil açıklama.
private struct AttributionRow: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
