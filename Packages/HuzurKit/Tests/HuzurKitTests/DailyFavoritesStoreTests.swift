import Foundation
import Testing
@testable import HuzurKit

@MainActor
@Test func dailyFavoritesPersistExactContentAndUseKindAndID() throws {
    let suite = "DailyFavoritesStoreTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = DailyFavoritesStore(defaults: defaults)
    let verse = DailyItem(id: "1", kind: .ayet, text: "İlk satır.\nİkinci satır.", reference: "Bakara 2:286", reviewed: true)
    let hadith = DailyItem(id: "1", kind: .hadis, text: "Hadis metni.", reference: "Buhârî, Îmân 4", reviewed: true)
    let revisedVerse = DailyItem(id: "1", kind: .ayet, text: "Güncellenen metin.", reference: verse.reference, reviewed: true)

    #expect(store.load().isEmpty)
    #expect(store.setFavorite(verse, isFavorite: true) == [verse])
    #expect(store.setFavorite(hadith, isFavorite: true) == [hadith, verse])
    #expect(store.setFavorite(revisedVerse, isFavorite: true) == [hadith, verse])
    #expect(DailyFavoritesStore.contains(revisedVerse, in: store.load()))

    let reopenedDefaults = try #require(UserDefaults(suiteName: suite))
    let reopenedStore = DailyFavoritesStore(defaults: reopenedDefaults)
    #expect(reopenedStore.load() == [hadith, verse])
    #expect(reopenedStore.setFavorite(revisedVerse, isFavorite: false) == [hadith])
    #expect(store.setFavorite(revisedVerse, isFavorite: false) == [hadith])
    #expect(store.setFavorite(hadith, isFavorite: false).isEmpty)
    #expect(reopenedStore.load().isEmpty)
}

@MainActor
@Test func dailyFavoritesRejectUnreviewedItemsAndBlankReferences() throws {
    let suite = "DailyFavoritesStoreTests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = DailyFavoritesStore(defaults: defaults)
    let unreviewed = DailyItem(id: "1", kind: .ayet, text: "Metin.", reference: "Bakara 2:286", reviewed: false)
    let noReference = DailyItem(id: "2", kind: .hadis, text: "Metin.", reference: " ", reviewed: true)

    #expect(store.setFavorite(unreviewed, isFavorite: true).isEmpty)
    #expect(store.setFavorite(noReference, isFavorite: true).isEmpty)
    #expect(store.load().isEmpty)
}

@Test func dailyShareTextPreservesOriginalTextAndReference() {
    let item = DailyItem(id: "1", kind: .ayet, text: "“İlk satır.”\nİkinci satır.", reference: "Bakara 2:286", reviewed: true)

    #expect(item.shareText == "“İlk satır.”\nİkinci satır.\nBakara 2:286")
}
