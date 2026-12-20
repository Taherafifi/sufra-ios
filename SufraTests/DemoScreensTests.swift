import XCTest
@testable import Sufra

/// The three screens a walk visits and presses a button on: المصروف · طلبات السداد · الأعضاء.
/// A demo with an empty list there is a picture of an empty state, and «امسح» و«رفض» و«فصل» get
/// pressed on nothing while the walk reports green. These assertions are why that cannot quietly
/// come back: each one fails the moment a list the demo needs goes empty again.
final class DemoScreensTests: XCTestCase {

    /// المصروف: the screen reads the document, and the document already carries one row.
    func testTheDemoSpendScreenHasARowToDelete() {
        let spends = DemoData.doc().spends
        XCTAssertFalse(spends.isEmpty, "المصروف في الديمو ليه صف واحد على الأقل، عشان «امسح» يتدوس")
        XCTAssertFalse(spends[0].who.isEmpty, "الصف بيقول اللي اتدفع له")
        XCTAssertGreaterThan(spends[0].amount, 0, "والمبلغ مكتوب، مش صفر")
    }

    /// طلبات السداد: one waiting for a decision, so «رفض» has something to refuse.
    func testTheDemoPaymentRequestsHaveOneWaitingForADecision() {
        let requests = DemoData.paymentRequestRows
        XCTAssertEqual(requests.count, 2, "طلب مستني وطلب اتأكد")
        XCTAssertEqual(requests.filter { $0.isPending }.count, 1, "طلب واحد مستني قرارك")
        XCTAssertTrue(requests.allSatisfy { $0.officerName.contains("ديمو") },
                      "كل الأسماء بتقول إنها ديمو، مش أسماء ناس")
    }

    /// الأعضاء: a deputy the owner can discharge, or «فصل» is not on the screen at all.
    func testTheDemoMembersHaveADeputyTheOwnerCanDischarge() {
        let members = DemoData.memberRows
        let deputies = members.filter { $0.role != "officer" && $0.role != "owner" }
        XCTAssertEqual(deputies.count, 1, "نائب واحد، وهو اللي «فصل» بيبان عليه")
        let deputy = deputies[0]
        // the signature grew an actor and a `found`: the caller says who is discharging and that
        // the roster row was read at all, because «not found» is its own refusal
        XCTAssertNil(InvitesEngine.dischargeProblem(actor: "owner", role: deputy.role,
                                                    linkedOfficer: !deputy.officerRef.isEmpty,
                                                    found: true),
                     "النائب مش مربوط بضابط، فالفصل مسموح لصاحب الكتيبة")
        XCTAssertTrue(members.allSatisfy { $0.displayName.contains("ديمو") },
                      "كل الأسماء بتقول إنها ديمو، مش أسماء ناس")
    }

    /// الدعوات: the members screen has a deputy section, and an empty one is not a tested one.
    func testTheDemoInvitesAreThereForTheMembersScreen() {
        XCTAssertEqual(DemoData.inviteRows.count, 1)
        XCTAssertEqual(DemoData.inviteRows[0].kind, "deputy")
        XCTAssertEqual(DemoData.inviteRows[0].code, "DEMO-DEPUTY-1")
    }
}
