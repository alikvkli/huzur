import Foundation
import Testing
import VakitKit

/// Sözleşme §12: `content` öğesinin isteğe bağlı detayı.
@Suite("Günün içeriği detayı")
struct DailyDetailTests {
    private func item(detail: String) throws -> DailyItem {
        let json = """
        {"items":[{"id":"1","kind":"ayet","text":"Kısa","reference":"İnşirâh 94:5","source":"Kur'ân-ı Kerîm","reviewed":true\(detail)}]}
        """
        let bundle = try JSONDecoder().decode(ContentBundle.self, from: Data(json.utf8))
        return try #require(ContentRepository(bundle: bundle).items.first)
    }

    @Test func detailIsDecoded() throws {
        let detail = try #require(item(detail: """
        ,"detail":{"grade":" ","lessons":["Ders"," "],"passage":[{"sura":94,"ayah":5,"arabic":"أ","text":"Meal"}],
        "credit":{"name":"QuranEnc.com","version":"1.0.1","url":"https://quranenc.com"},"yeni":1}
        """).detail)
        #expect(detail.grade == nil)
        #expect(detail.lessons == ["Ders"])
        #expect(detail.passage.map(\.ayah) == [5])
        #expect(detail.credit.label == "QuranEnc.com, 1.0.1")
    }

    @Test(arguments: [
        "",
        #","detail":null"#,
        #","detail":"metin""#,
        #","detail":{"explanation":"Kaynaksız"}"#,
        #","detail":{"explanation":"a","credit":{"name":" "}}"#,
        #","detail":{"credit":{"name":"a"}}"#,
        #","detail":{"passage":[{"sura":115,"ayah":1,"arabic":"أ","text":"b"}],"credit":{"name":"a"}}"#,
        #","detail":{"passage":[{"sura":1,"ayah":1,"arabic":" ","text":"b"}],"credit":{"name":"a"}}"#,
    ])
    func invalidDetailIsDroppedAndTheItemStays(detail: String) throws {
        let item = try item(detail: detail)
        #expect(item.text == "Kısa")
        #expect(item.detail == nil)
    }

    @Test func itemStoredBeforeDetailsStillDecodes() throws {
        let old = #"{"id":"1","kind":"hadis","text":"a","reference":"b","reviewed":true}"#
        #expect(try JSONDecoder().decode(DailyItem.self, from: Data(old.utf8)).detail == nil)
        let new = DailyItem(id: "1", kind: .hadis, text: "a", reference: "b", reviewed: true,
                            detail: DailyDetail(explanation: "c", credit: .init(name: "HadeethEnc.com")))
        #expect(try JSONDecoder().decode(DailyItem.self, from: JSONEncoder().encode(new)) == new)
    }
}
