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

    /// A figure written as text is read, not refused: that is what the document actually holds, and
    /// reading it is what keeps the money on screen (item 77ج).
    func testAPayloadWithATextFigureIsStillADocument() {
        let loaded = AppModel.loadedDocument(data("""
        [{"version":7,"data":{"per":"3","cash0":"1200"}}]
        """))
        XCTAssertEqual(loaded?.doc.cash0 ?? -1, 1200, accuracy: 0.001)
        XCTAssertEqual(loaded?.version, 7)
    }

    /// A load with no version in it is not a document: the two halves are published together or not
    /// at all, and a write cannot be made without the version it was read at.
    func testAPayloadWithNoVersionGivesNothing() {
        XCTAssertNil(AppModel.loadedDocument(data("""
        [{"data":{"per":3,"cash0":1200}}]
        """)), "a document with no version must not be published as one")
    }

    /// The raw half is required too: without it a write has nothing to carry.
    func testAPayloadWithNoRawDocumentGivesNothing() {
        XCTAssertNil(AppModel.loadedDocument(data("""
        [{"version":7,"data":"not an object"}]
        """)))
    }

    /// A document from a build that knows a shape this one does not is refused at the load, not at
    /// the first write: the screens must not draw figures off a shape they cannot read (item 40).
    func testALoadOfANewerDocumentIsRefusedBeforeAnyScreen() {
        let json = """
        [{"version":9,"data":{"schema":\(DocSchema.current + 1),"cash0":1200}}]
        """
        guard case .tooNew(let number) = AppModel.loadResult(data(json)) else {
            return XCTFail("a newer document is refused at the load, not at the first write")
        }
        XCTAssertEqual(number, DocSchema.current + 1)
        XCTAssertNil(AppModel.loadedDocument(data(json)),
                     "and it never reaches the screens as a document")
    }

    /// A document with no number in it is this build's to read and to write, so the load goes
    /// through and the number is added on the next write (item 40).
    func testAnOldDocumentWithNoNumberStillLoads() {
        guard case .ok(let loaded) = AppModel.loadResult(data("""
        [{"version":7,"data":{"cash0":1200}}]
        """)) else {
            return XCTFail("a document written before the number existed is still a document")
        }
        XCTAssertEqual(loaded.version, 7)
    }

    func testAnEmptyAnswerGivesNothing() {
        XCTAssertNil(AppModel.loadedDocument(data("[]")))
        XCTAssertNil(AppModel.loadedDocument(data("not json at all")))
    }
}
