import VakitKit
import SwiftUI

struct DailyShareCard: Transferable {
    let item: DailyItem

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in
            try await card.render()
        }
    }

    @MainActor
    private func render() throws -> Data {
        let card = DailyQuotation(item: item, ink: .black, secondaryInk: .black.opacity(0.7))
            .padding(28)
            .frame(width: 360, alignment: .leading)
            .background(.white)
            .environment(\.dynamicTypeSize, .large)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        renderer.isOpaque = true
        guard let data = renderer.uiImage?.pngData() else {
            throw CocoaError(.fileWriteUnknown)
        }
        return data
    }
}
