import XCTest
@testable import Sufra

/// حذف الحساب: the word he has to type, and the refusal that keeps an owner from walking away from
/// a battalion that still has members.
final class AccountDeletionTests: XCTestCase {

    func testTheWordHasToBeTypedExactly() {
        XCTAssertNil(AccountDeletion.problem(typed: "حذف"))
        XCTAssertNil(AccountDeletion.problem(typed: "  حذف  "), "spaces around it are trimmed")
        XCTAssertEqual(AccountDeletion.problem(typed: ""), "ما اتحذفش")
        XCTAssertEqual(AccountDeletion.problem(typed: "احذف"), "ما اتحذفش")
        XCTAssertEqual(AccountDeletion.problem(typed: "حذف حسابي"), "ما اتحذفش")
    }

    /// The refusal is the web app's own sentence, and it says what to do about it.
    func testTheOwnersRefusalSaysWhatToDo() {
        XCTAssertEqual(AccountDeletion.ownerRefusal,
                       "أنت مسؤول كتيبة فيها أعضاء. انقل المسؤولية لحد تاني أو افصل الأعضاء، وبعدها احذف حسابك.")
        XCTAssertTrue(AccountDeletion.ask.contains("الحذف مش بيرجع"))
    }
}
