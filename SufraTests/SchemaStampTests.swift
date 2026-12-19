import XCTest
@testable import Sufra

/// The document carries the shape it was written in (item 40).
///
/// There is no migration: an old document without the number reads as 0 and is written as 1, and
/// nothing in it is rewritten to get there. What the number stops is a build writing over a shape
/// it does not know.
final class SchemaStampTests: XCTestCase {

    func testADocumentWrittenBeforeTheNumberReadsAsZero() {
        XCTAssertEqual(DocSchema.of(["cash0": 1200]), 0)
        XCTAssertFalse(DocSchema.tooNew(["cash0": 1200]), "an old document is this build's to write")
    }

    func testAWriteStampsTheNumber() {
        let stamped = DocSchema.stamped(["cash0": 1200])
        XCTAssertEqual(stamped["schema"] as? Int, DocSchema.current)
        XCTAssertEqual(stamped["cash0"] as? Int, 1200, "nothing else in the document moves")
    }

    func testStampingNeverLowersANumber() {
        let stamped = DocSchema.stamped(["schema": 1, "cash0": 10])
        XCTAssertEqual(stamped["schema"] as? Int, 1)
    }

    func testANumberWrittenAsTextIsStillTheNumber() {
        XCTAssertEqual(DocSchema.of(["schema": "1"]), 1)
        XCTAssertEqual(DocSchema.of(["schema": NSNumber(value: 1)]), 1)
    }

    func testADocumentFromANewerBuildIsRefused() {
        let newer: [String: Any] = ["schema": DocSchema.current + 1]
        XCTAssertTrue(DocSchema.tooNew(newer))
        XCTAssertFalse(DocSchema.tooNewNote.isEmpty, "a refusal is a sentence he can read, not a code")
        XCTAssertTrue(DocSchema.tooNewNote.contains("أحدث"))
    }

    func testTheStampSurvivesTheReader() throws {
        let json = try JSONSerialization.data(withJSONObject: DocSchema.stamped(["cash0": "1200"]))
        let doc = try JSONDecoder().decode(BattalionData.self, from: json)
        XCTAssertEqual(doc.cash0, 1200, accuracy: 0.001, "the number the write added does not disturb the read")
        XCTAssertEqual(doc.rejectedRows, 0)
    }

    /// The schema number goes through the one reader (item 264). A number written as text is that
    /// number, and text that is not a number is not «no number»: the document says it carries a
    /// shape, this build cannot tell which one, so it is refused rather than written over.
    func testASchemaNumberWrittenAsTextIsReadByTheOneReader() {
        XCTAssertEqual(DocSchema.of(["schema": "١"]), 1, "Arabic digits are the same number")
        XCTAssertEqual(DocSchema.of(["schema": "1"]), 1)
        XCTAssertEqual(DocSchema.of([:]), 0, "a document written before there was a number")
        XCTAssertTrue(DocSchema.tooNew(["schema": "مفيش"]),
                      "text that is not a number is not «no number»")
        XCTAssertTrue(DocSchema.tooNewNote.contains("مش مقروء"), "and the sentence says so")
    }

}
