import XCTest
@testable import Sufra

/// الجلسة الميتة على مستوى التطبيق: what is actually left on the phone when a session ends.
///
/// `clearDocument()` is the whole of what stands between one account's battalion and the next
/// account signed in on the same phone: the document lives in memory only. These tests load the
/// demo battalion for real, then end the session the way the app ends it.
@MainActor
final class DeadSessionTests: XCTestCase {

    /// A battalion that is really loaded, so «بعد التنضيف مفيش حاجة» means something.
    private func loaded() -> AppModel {
        let m = AppModel()
        m.enterDemo(role: "owner")
        return m
    }

    func testTheDemoBattalionIsActuallyLoaded() {
        let m = loaded()
        XCTAssertEqual(m.memberState, .loaded)
        XCTAssertFalse(m.battalionID.isEmpty)
        XCTAssertGreaterThan(m.version, 0)
        XCTAssertFalse(m.rawDoc.isEmpty)
        XCTAssertFalse(m.doc.allBuys.isEmpty, "the seed has purchases, so an empty one after clearing means something")
        XCTAssertNotNil(m.lastLoaded)
    }

    /// Nothing of the battalion survives the clear: not the document, not the figures computed from
    /// it, not the battalion it belongs to, not the receipts read out of it.
    func testClearingTheDocumentLeavesNothingOfTheBattalion() {
        let m = loaded()
        m.clearDocument()
        XCTAssertTrue(m.doc.allBuys.isEmpty)
        XCTAssertTrue(m.doc.meals.isEmpty)
        XCTAssertTrue(m.doc.opening.isEmpty)
        XCTAssertEqual(m.doc.per, 0)
        XCTAssertEqual(m.doc.cash0, 0)
        XCTAssertTrue(m.rawDoc.isEmpty)
        XCTAssertEqual(m.version, 0)
        XCTAssertEqual(m.battalionID, "")
        XCTAssertEqual(m.stock.totalValue, 0)
        XCTAssertTrue(m.stock.lines.isEmpty)
        XCTAssertEqual(m.today, "")
        XCTAssertNil(m.lastLoaded)
        XCTAssertTrue(m.expiringReceipts.isEmpty)
    }

    /// Signing out drops the battalion with the session. It used to clear the session, the member and
    /// the stock, and leave the document sitting in memory.
    func testSigningOutDropsTheBattalionToo() {
        let m = loaded()
        m.signOut()
        XCTAssertNil(m.session)
        XCTAssertNil(m.member)
        XCTAssertEqual(m.memberState, .loading)
        XCTAssertTrue(m.doc.allBuys.isEmpty)
        XCTAssertTrue(m.rawDoc.isEmpty)
        XCTAssertEqual(m.battalionID, "")
        XCTAssertEqual(m.stock.totalValue, 0)
    }

    /// The server answered, and the answer is that this account is in no battalion. That is the join
    /// screen, not a failure, and not the old battalion's figures underneath it.
    func testAMemberThatIsGoneIsTheAbsentStateNotAFailure() {
        let m = loaded()
        m.memberGone()
        XCTAssertEqual(m.memberState, .absent)
        XCTAssertNil(m.member)
        XCTAssertTrue(m.doc.allBuys.isEmpty)
        XCTAssertTrue(m.rawDoc.isEmpty)
        XCTAssertEqual(RootGate.screen(hasSession: true, memberState: m.memberState, role: "owner"),
                       .join)
    }

    /// A demo session has no account to probe, and the probe must not fire at a real server for it.
    func testTheProbeDoesNotRunAgainstADemoSession() async {
        let m = loaded()
        let answer = await m.probeAccount()
        XCTAssertEqual(answer, .unsure)
    }

    /// النداء العادي: ٤٠١ على قراءة يعني الجلسة خلصت. الضابط بيطلع برّه، والمستند بيروح معاه.
    func testA401OnAReadSignsTheOfficerOutAndDropsTheBattalion() {
        let m = loaded()
        XCTAssertTrue(m.applySessionVerdict(401, nil, path: "/rest/v1/members?select=role"))
        XCTAssertNil(m.session)
        XCTAssertNil(m.member)
        XCTAssertTrue(m.doc.allBuys.isEmpty)
        XCTAssertEqual(m.error, SessionNote.ended)
        XCTAssertEqual(RootGate.screen(hasSession: m.session != nil, memberState: m.memberState,
                                       role: "owner"), .signIn)
    }

    /// كلمة سر غلط على شاشة الدخول: ٤٠١ برضه، ومش جلسة ميتة. مفيش طرد، ومفيش رسالة بتتبدّل.
    func testA401OnTheSignInFormEndsNothing() {
        let m = loaded()
        XCTAssertFalse(m.applySessionVerdict(401, "Invalid login credentials",
                                             path: "/auth/v1/token?grant_type=password"))
        XCTAssertNotNil(m.session)
        XCTAssertFalse(m.doc.allBuys.isEmpty)
        XCTAssertNotEqual(m.error, SessionNote.ended)
    }

    /// التوكن اللي بيجدّد نفسه مات: الجلسة ميتة، والطرد هو الصح.
    func testA401OnTheRefreshEndsTheSession() {
        let m = loaded()
        XCTAssertTrue(m.applySessionVerdict(401, "Invalid Refresh Token",
                                            path: "/auth/v1/token?grant_type=refresh_token"))
        XCTAssertNil(m.session)
        XCTAssertTrue(m.doc.allBuys.isEmpty)
    }

    /// السيرفر وقع: مفيش طرد، والضابط بيفضل على شغله.
    func testAServerFailureEndsNothing() {
        let m = loaded()
        XCTAssertFalse(m.applySessionVerdict(500, "internal error", path: "/rest/v1/members"))
        XCTAssertFalse(m.applySessionVerdict(401, "Invalid API key", path: "/rest/v1/members"))
        XCTAssertNotNil(m.session)
        XCTAssertFalse(m.doc.allBuys.isEmpty)
    }
}
