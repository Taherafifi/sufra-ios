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

    /// بند ١٤٩ اتغيّر بقرار ٢٠٢٦-١٢-١٩: الشرط بقى «آخر مسؤول»، مش «صاحب كتيبة فيها أعضاء».
    ///
    /// الاختبار القديم كان بيثبّت حاجتين بقوا غلط: إن صاحب كتيبة فيها تلات حسابات متمسك، وإن النائب
    /// عمره ما متمسك. الاتنين اتغيروا: العدد بيعدّ المسؤولين مش الأعضاء، والنائب اللي لوحده متمسك
    /// زي صاحب الكتيبة اللي لوحده.
    func testTheGateCountsManagersNotMembers() {
        XCTAssertEqual(AccountDeletion.blocked(role: "owner", managersInBattalion: 1),
                       AccountDeletion.lastManagerRefusal,
                       "owner on his own: held back")
        XCTAssertNil(AccountDeletion.blocked(role: "owner", managersInBattalion: 2),
                     "an owner with a deputy may delete")
        XCTAssertEqual(AccountDeletion.blocked(role: "deputy", managersInBattalion: 1),
                       AccountDeletion.lastManagerRefusal,
                       "a deputy on his own is the last manager too")
        XCTAssertNil(AccountDeletion.blocked(role: "officer", managersInBattalion: 1),
                     "an officer is never held back")
        XCTAssertNil(AccountDeletion.blocked(role: "", managersInBattalion: nil),
                     "nothing read yet: the server decides")
    }

    /// The refusal is the web app's own sentence, and it says what to do about it.
    func testTheOwnersRefusalSaysWhatToDo() {
        XCTAssertEqual(AccountDeletion.ownerRefusal,
                       "أنت مسؤول كتيبة فيها أعضاء. انقل المسؤولية لحد تاني أو افصل الأعضاء، وبعدها احذف حسابك.")
        XCTAssertTrue(AccountDeletion.ask.contains("الحذف مش بيرجع"))
    }
}
