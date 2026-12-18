import XCTest
@testable import Sufra

/// The document the screens read and the document a write pushes back are the same bytes (item 38).
///
/// The load used to publish the raw document before the typed one: a payload that did not decode left
/// the raw full and the readable empty, so every screen showed zero while the next write carried the
/// full document over a version nobody had read. Now the two are published together, or neither is.
@MainActor
final class DocumentLoadTests: XCTestCase {

    private func data(_ json: String) -> Data { Data(json.utf8) }

    func testAGoodPayloadGivesBothHalvesAndTheVersion() throws {
        let loaded = try XCTUnwrap(AppModel.loadedDocument(data("""
        [{"version":7,"data":{"per":3,"cash0":1200,"officers":[{"id":"o1","name":"محمود"}]}}]
        """)))
        XCTAssertEqual(loaded.version, 7)
        XCTAssertEqual(loaded.doc.per, 3, accuracy: 0.001)
        XCTAssertEqual(loaded.doc.cash0, 1200, accuracy: 0.001)
        XCTAssertEqual(loaded.raw["cash0"] as? Double, 1200, "the raw half carries the same document")
        XCTAssertEqual(loaded.doc.officers.first?.name, "محمود")
    }

    /// A field of the wrong type is the shape of a document the app cannot read: nothing is published.
    func testAPayloadThatDoesNotDecodeGivesNothing() {
        XCTAssertNil(AppModel.loadedDocument(data("""
        [{"version":7,"data":{"per":"مش رقم","cash0":1200}}]
        """)), "a bad field must not leave an empty readable document next to a full raw one")
    }

    /// The raw half is required too: without it a write has nothing to carry.
    func testAPayloadWithNoRawDocumentGivesNothing() {
        XCTAssertNil(AppModel.loadedDocument(data("""
        [{"version":7,"data":"not an object"}]
        """)))
    }

    func testAnEmptyAnswerGivesNothing() {
        XCTAssertNil(AppModel.loadedDocument(data("[]")))
        XCTAssertNil(AppModel.loadedDocument(data("not json at all")))
    }
}
