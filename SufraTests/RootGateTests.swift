import XCTest
@testable import Sufra

/// البوابة: who sees what after sign-in. The manager's screens carry the whole battalion, so every
/// case here is about the app failing closed: a member row that has not arrived, one that could not
/// be fetched, or a role this build does not know never reaches them.
final class RootGateTests: XCTestCase {

    private func screen(_ state: MemberState, role: String?, session: Bool = true,
                        status: String? = nil) -> RootGate.Screen {
        RootGate.screen(hasSession: session, memberState: state, role: role, status: status)
    }

    func testNoSessionIsTheSignInForm() {
        XCTAssertEqual(screen(.loading, role: nil, session: false), .signIn)
        XCTAssertEqual(screen(.loaded, role: "owner", session: false), .signIn)
    }

    /// The member row is still on its way: nothing opens, and the manager's screens are not shown
    /// on the way past.
    func testAMemberRowOnItsWayShowsNothingYet() {
        XCTAssertEqual(screen(.loading, role: nil), .loading)
        XCTAssertEqual(screen(.loading, role: "officer"), .loading)
    }

    /// The members request failed: no screens at all, so an officer on a bad connection cannot end
    /// up looking at the manager's battalion.
    func testAFailedMembersRequestOpensNothing() {
        XCTAssertEqual(screen(.failed, role: nil), .failed)
        XCTAssertEqual(screen(.failed, role: "owner"), .failed)
    }

    func testTheServerSayingNoBattalionIsTheJoinScreen() {
        XCTAssertEqual(screen(.absent, role: nil), .join)
    }

    func testAnOwnerOrADeputyGetsTheManagerScreens() {
        XCTAssertEqual(screen(.loaded, role: "owner"), .manager)
        XCTAssertEqual(screen(.loaded, role: "deputy"), .manager)
    }

    func testAnOfficerGetsTheOfficerScreen() {
        XCTAssertEqual(screen(.loaded, role: "officer"), .officer)
    }

    /// A role that came back empty, or one this build has never heard of, is not a manager.
    func testAnUnknownOrMissingRoleNeverGetsTheManagerScreens() {
        XCTAssertEqual(screen(.loaded, role: nil), .officer)
        XCTAssertEqual(screen(.loaded, role: ""), .officer)
        XCTAssertEqual(screen(.loaded, role: "admin"), .officer)
        XCTAssertEqual(screen(.loaded, role: "Owner"), .officer)
        XCTAssertEqual(screen(.loaded, role: "officer "), .officer)
    }

    /// The one rule that matters: nothing but a loaded manager role opens the manager's screens.
    func testNothingButALoadedManagerReachesTheManagerScreens() {
        for state in [MemberState.loading, .failed, .absent] {
            for role in [nil, "owner", "deputy", "officer"] as [String?] {
                XCTAssertNotEqual(screen(state, role: role), .manager,
                                  "\(state) with role \(String(describing: role)) reached the manager")
            }
        }
        XCTAssertNotEqual(screen(.loaded, role: nil), .manager)
        XCTAssertNotEqual(screen(.loaded, role: "officer"), .manager)
        XCTAssertNotEqual(screen(.loaded, role: "admin"), .manager)
    }

    /// Only the two manager roles are manager roles, whatever else the server sends.
    func testTheManagerRolesAreOwnerAndDeputyOnly() {
        XCTAssertEqual(RootGate.managerRoles, ["owner", "deputy"])
    }

    /// عضو مفصول بجلسة شغالة: مايشوفش شاشة مسؤول ولا شاشة ضابط، ويشوف رسالة الفصل.
    /// السيرفر بيرفض كل حاجة يحاولها، فالشاشة ما تعرضش أزرار بتفشل.
    func testADischargedManagerNeverReachesTheManagerScreens() {
        for role in ["owner", "deputy"] {
            XCTAssertEqual(screen(.loaded, role: role, status: "discharged"), .discharged,
                           "a discharged \(role) still had the manager's screens")
        }
        XCTAssertEqual(screen(.loaded, role: "officer", status: "discharged"), .discharged)
        XCTAssertEqual(screen(.loaded, role: nil, status: "discharged"), .discharged)
    }

    /// الحالة النشطة: مفيش أي تغيير في اللي بيشوفه. دي أهم حالة في التعديل — أي حركة هنا بتكسر
    /// شاشة حد شغال.
    func testAnActiveMemberSeesExactlyWhatHeSawBefore() {
        XCTAssertEqual(screen(.loaded, role: "owner", status: "active"), .manager)
        XCTAssertEqual(screen(.loaded, role: "deputy", status: "active"), .manager)
        XCTAssertEqual(screen(.loaded, role: "officer", status: "active"), .officer)
        XCTAssertEqual(screen(.loaded, role: nil, status: "active"), .officer)
    }

    /// المفصول اللي انضم لكتيبة تانية: السيرفر بيرجّع الصف `active`، والبوابة لازم تسيبه يدخل على
    /// طول بدل ما يفضل على شاشة الفصل.
    func testAMemberWhoRejoinsIsNotStuckOnTheDischargedScreen() {
        XCTAssertEqual(screen(.loaded, role: "officer", status: "discharged"), .discharged)
        XCTAssertEqual(screen(.loaded, role: "officer", status: "active"), .officer,
                       "after rejoining he must leave the discharged screen by himself")
        XCTAssertEqual(screen(.loaded, role: "deputy", status: "active"), .manager)
    }

    /// الصف اللي ما وصلش فيه `status` (نسخة قديمة من السيرفر، أو عمود لسه ما اتقراش) بيتعامل
    /// كـ`active`، زي `coalesce(status,'active')` على السيرفر. من غير كده أي تعطّل في القراءة
    /// بيقفل الشاشات على كل الناس.
    func testAMissingStatusReadsAsActive() {
        XCTAssertEqual(screen(.loaded, role: "owner"), .manager)
        XCTAssertEqual(screen(.loaded, role: "deputy", status: nil), .manager)
        XCTAssertEqual(screen(.loaded, role: "officer", status: ""), .officer)
    }
}
