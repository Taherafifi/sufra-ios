import XCTest
@testable import Sufra

/// إرسال الكشوف: the per-officer mark the month close reads. One stamp per officer, kept when
/// another is marked, and the count that tells him who is still owed a statement.
final class StatementsEngineTests: XCTestCase {

    private func officers(_ json: String) throws -> [Officer] {
        try JSONDecoder().decode([Officer].self, from: Data(json.utf8))
    }

    private let two = """
    [{"id":"o1","name":"محمود","ph":"0100"},{"id":"o2","name":"سيد","ph":""}]
    """

    func testTheStampIsADateAndTime() {
        let stamp = StatementsEngine.stamp(Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(stamp.count, 16, stamp)
        XCTAssertTrue(stamp.contains(" "), stamp)
        XCTAssertEqual(stamp.prefix(4), "2027", "the year comes first, so it sorts")
    }

    func testOneMarkDoesNotDisturbAnother() throws {
        let first = StatementsEngine.marked(["sent": ["o2": "2026-12-15 09:00"]],
                                            officerID: "o1", stamp: "2026-12-16 10:00")
        let map = StatementsEngine.sent(first)
        XCTAssertEqual(map["o1"], "2026-12-16 10:00")
        XCTAssertEqual(map["o2"], "2026-12-15 09:00", "the other officer keeps his")
    }

    /// The count is the officers whose statement has no mark, and «تمام» when there are none left.
    func testTheCountIsWhatIsStillOwed() throws {
        let roll = try officers(two)
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: [:]).map { $0.id }, ["o1", "o2"])
        XCTAssertEqual(StatementsEngine.headline(officers: roll, sent: [:]), "2 لسه")
        let partly = ["o1": "2026-12-16 10:00"]
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: partly).map { $0.id }, ["o2"])
        XCTAssertEqual(StatementsEngine.headline(officers: roll, sent: partly), "1 لسه")
        let all = ["o1": "2026-12-16 10:00", "o2": "2026-12-16 10:00"]
        XCTAssertEqual(StatementsEngine.headline(officers: roll, sent: all), "تمام — كل الكشوف اتبعتت")
    }

    /// A mark is one officer's, and it can be taken back without touching anyone else's.
    func testAMarkIsOneOfficersAndCanBeTakenBack() throws {
        let roll = try officers(two)
        let one = StatementsEngine.marked([:], officerID: "o1", stamp: "2026-12-16 11:00")
        XCTAssertEqual(StatementsEngine.sent(one).count, 1)
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: StatementsEngine.sent(one)).map { $0.id },
                       ["o2"])

        let second = StatementsEngine.marked(one, officerID: "o2", stamp: "2026-12-16 11:30")
        XCTAssertEqual(StatementsEngine.sent(second)["o1"], "2026-12-16 11:00")
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: StatementsEngine.sent(second)).count, 0)

        let back = StatementsEngine.cleared(second, officerID: "o2")
        XCTAssertEqual(StatementsEngine.sent(back)["o1"], "2026-12-16 11:00")
        XCTAssertNil(StatementsEngine.sent(back)["o2"])
        XCTAssertEqual(StatementsEngine.left(officers: roll, sent: StatementsEngine.sent(back)).map { $0.id },
                       ["o2"])
    }

    /// A document with no marks at all, and one whose marks are not text, read as empty.
    func testADocumentWithoutMarksReadsEmpty() {
        XCTAssertTrue(StatementsEngine.sent([:]).isEmpty)
        XCTAssertTrue(StatementsEngine.sent(["sent": ["o1": 5]]).isEmpty)
    }

    /// Two officers with the same name get two files. One file for both meant the second write
    /// replaced the first, and both rows went on pointing at it.
    func testTwoOfficersWithTheSameNameGetTwoFiles() {
        let first = StatementsEngine.fileName(name: "محمود", officerID: "o1")
        let second = StatementsEngine.fileName(name: "محمود", officerID: "o2")
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(first.hasPrefix("كشف-محمود"), first)
        XCTAssertTrue(first.hasSuffix(".pdf"), first)
        XCTAssertEqual(StatementsEngine.fileName(name: "محمود", officerID: "o1"), first,
                       "the same officer always lands on the same file")
        XCTAssertFalse(StatementsEngine.fileName(name: "أ/ب", officerID: "o1").contains("/"),
                       "a slash in a name is not a folder")
    }
}
