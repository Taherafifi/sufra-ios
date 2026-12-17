import XCTest
@testable import Sufra

/// البوابة: who sees what after sign-in. The manager's screens carry the whole battalion, so every
/// case here is about the app failing closed: a member row that has not arrived, one that could not
/// be fetched, or a role this build does not know never reaches them.
final class RootGateTests: XCTestCase {

    private func screen(_ state: MemberState, role: String?, session: Bool = true) -> RootGate.Screen {
        RootGate.screen(hasSession: session, memberState: state, role: role)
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
}
