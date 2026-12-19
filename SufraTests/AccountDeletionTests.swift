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

    /// The other refusal: money still on the account. Both directions, the figure through the app's
    /// own formatter, and no minus sign in either sentence.
    func testBalanceRefusalSpeaksBothDirections() {
        XCTAssertEqual(AccountDeletion.balanceRefusal(in: "balance_not_zero:12.5"),
                       "عليك 12.5 جنيه، سدّدها الأول، وبعدها تقدر تحذف حسابك")
        XCTAssertEqual(AccountDeletion.balanceRefusal(in: "balance_not_zero:-12.5"),
                       "ليك 12.5 جنيه، استردها الأول، وبعدها تقدر تحذف حسابك")
        XCTAssertEqual(AccountDeletion.balanceRefusal(in: "balance_not_zero:1234.5"),
                       "عليك 1,234.5 جنيه، سدّدها الأول، وبعدها تقدر تحذف حسابك",
                       "grouped the way every other figure in the app is")
    }

    func testBalanceRefusalStaysOutOfTheWayOfTheOtherAnswers() {
        XCTAssertNil(AccountDeletion.balanceRefusal(in: "owner_has_members"))
        XCTAssertNil(AccountDeletion.balanceRefusal(in: "balance_not_zero:0"),
                     "a zero balance is not a refusal, so the server's own text stays")
        XCTAssertNil(AccountDeletion.balanceRefusal(in: "balance_not_zero"),
                     "no figure, no sentence: the caller keeps the server's text")
    }
}
