import SwiftUI
import VakitKit

/// Günün içeriğinin tamamı: ayetler ya da hadisin açıklaması, en sonda kaynağı. (GD-FR-002)
struct DailyDetailView: View {
    let item: DailyItem
    let detail: DailyDetail
    let atmosphere: Atmosphere

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 12) {
                        DailyQuotation(item: item, ink: atmosphere.ink, secondaryInk: atmosphere.inkSecondary)
                        if let grade = detail.grade {
                            Text(verbatim: grade)
                                .font(VakitFont.reference)
                                .foregroundStyle(atmosphere.inkSecondary)
                        }
                    }

                    ForEach(detail.passage, id: \.self) { verse in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(Self.arabic(verse.arabic))
                                .font(.title)
                                .lineSpacing(12)
                                .foregroundStyle(atmosphere.ink)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .environment(\.layoutDirection, .rightToLeft)
                            Text(verbatim: "\(verse.ayah). \(verse.text)")
                                .font(.body)
                                .lineSpacing(4)
                                .foregroundStyle(atmosphere.ink)
                        }
                    }

                    if let fullText = detail.fullText, fullText != item.text {
                        paragraph(fullText)
                    }
                    if let explanation = detail.explanation {
                        section(PanelText.string("Açıklama")) { paragraph(explanation) }
                    }
                    if !detail.lessons.isEmpty {
                        section(PanelText.string("Öğrettikleri")) {
                            ForEach(detail.lessons, id: \.self) { paragraph($0) }
                        }
                    }

                    Text(PanelText.string("Kaynak: \(detail.credit.label)", arguments: [.text(detail.credit.label)]))
                        .font(.footnote)
                        .foregroundStyle(atmosphere.inkSecondary)
                        .accessibilityIdentifier("daily.detail.credit")
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .background(atmosphere.top.ignoresSafeArea())
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PanelText.string("Kapat")) { dismiss() }
                        .tint(atmosphere.ink)
                }
            }
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundStyle(atmosphere.ink)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func paragraph(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.body)
            .lineSpacing(4)
            .foregroundStyle(atmosphere.ink)
    }

    /// Ekran okuyucu metni Arapça seslendirir (GD-FR-004).
    private static func arabic(_ text: String) -> AttributedString {
        var value = AttributedString(text)
        value.languageIdentifier = "ar"
        return value
    }
}
