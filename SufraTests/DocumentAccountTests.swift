import XCTest
@testable import Sufra

/// The document on screen belongs to the account that answered (item 47).
///
/// A load that comes back with no readable document, or a sign-out, used to leave the previous
/// battalion's document in place: its officers, its cash and its days drawn as the next account's.
final class DocumentAccountTests: XCTestCase {

    func testTheSameBattalionKeepsItsDocument() {
        XCTAssertTrue(DocumentLoad.sameAccount(previous: "b1", next: "b1"))
    }

    func testAnotherBattalionDoesNotInheritTheOldDocument() {
        XCTAssertFalse(DocumentLoad.sameAccount(previous: "b1", next: "b2"))
    }

    func testAnAnswerWithNoBattalionKeepsNothing() {
        XCTAssertFalse(DocumentLoad.sameAccount(previous: "b1", next: ""),
                       "a member with no battalion has no document of his own to show")
        XCTAssertFalse(DocumentLoad.sameAccount(previous: "", next: ""))
    }

    /// What a cleared model reads: no officers, no money, no days — not the last account's.
    func testAClearedDocumentReadsAsEmpty() {
        let cleared = BattalionData()
        XCTAssertEqual(cleared.officers.count, 0)
        XCTAssertEqual(cleared.cash0, 0, accuracy: 0.001)
        XCTAssertEqual(cleared.days.count, 0)
        XCTAssertEqual(cleared.rejectedRows, 0)
    }
}
