import XCTest
@testable import Sufra

/// الدعوات: how a code is read, what it has to look like, what the officer list says, and who may
/// be removed. The web app's own rules, tested without a server.
final class InvitesEngineTests: XCTestCase {

    /// A pasted code works whatever it looks like: Arabic digits become Latin, dashes and spaces
    /// go, and it is read as capitals.
    func testACodeIsReadWhateverItLooksLike() {
        XCTAssertEqual(InvitesEngine.normalise("abcd-efgh-1234"), "ABCDEFGH1234")
        XCTAssertEqual(InvitesEngine.normalise(" ABCD EFGH 1234 "), "ABCDEFGH1234")
        XCTAssertEqual(InvitesEngine.normalise("١٢٣٤٥٦٧٨٩٠AB"), "1234567890AB")
        XCTAssertEqual(InvitesEngine.normalise("abcd–efgh–١٢٣٤"), "ABCDEFGH1234",
                       "a long dash from a phone keyboard is not a character")
    }

    /// Twelve letters and digits, and the refusal says how many were written.
    func testACodeHasToBeTwelveCharacters() {
        XCTAssertNil(InvitesEngine.codeProblem("ABCD-EFGH-1234"))
        XCTAssertEqual(InvitesEngine.codeProblem("ABCD"),
                       "الكود لازم يكون ١٢ حرف ورقم، والمكتوب 4. اتأكد منه (تقدر تلصقه بدل ما تكتبه)")
        XCTAssertNotNil(InvitesEngine.codeProblem("ABCDEFGH12345"))
    }

    /// It is shown to him in groups of four, the way the web app prints it.
    func testACodeIsShownInGroupsOfFour() {
        XCTAssertEqual(InvitesEngine.display("abcdefgh1234"), "ABCD-EFGH-1234")
        XCTAssertEqual(InvitesEngine.display("ABCD-EFGH-1234"), "ABCD-EFGH-1234")
    }

    /// What the manager's list says about one officer.
    func testTheOfficerListSaysRegisteredInvitedOrNeither() throws {
        XCTAssertEqual(InvitesEngine.officerState(registered: true, invite: nil), "✓ مسجّل بالتطبيق")
        let invite = try JSONDecoder().decode(Invite.self, from: Data("""
        {"code":"abcdefgh1234","kind":"officer","officer_ref":"o1","display_name":"محمود"}
        """.utf8))
        XCTAssertEqual(InvitesEngine.officerState(registered: false, invite: invite), "ABCD-EFGH-1234")
        XCTAssertEqual(InvitesEngine.officerState(registered: false, invite: nil), "لسه ما اتدعاش")
        XCTAssertEqual(invite.officerRef, "o1")
    }

    /// The owner is never removed, and a member tied to an officer goes through that officer's
    /// departure first so his money is settled.
    func testWhoCannotBeRemoved() {
        XCTAssertEqual(InvitesEngine.dischargeProblem(role: "owner", linkedOfficer: false),
                       "صاحب الكتيبة مش بيتفصل.")
        XCTAssertEqual(InvitesEngine.dischargeProblem(role: "officer", linkedOfficer: true),
                       "العضو ده مربوط بضابط في الميس. سجّل إنه مشي من شاشة الضباط الأول، عشان حسابه يتقفل صح، وبعدها افصله من هنا.")
        XCTAssertNil(InvitesEngine.dischargeProblem(role: "deputy", linkedOfficer: false),
                     "a deputy with no officer row can be removed")
        XCTAssertEqual(InvitesEngine.dischargeQuestion("سيد"), "فصل سيد من الكتيبة؟")
    }

    /// The admin panel's three answers about a code.
    func testAnAdminCodeIsUsedOpenOrExpired() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(InvitesEngine.adminState(usedAt: "2026-12-01T00:00:00Z",
                                                expiresAt: "2026-12-20T00:00:00Z", now: now),
                       "مستخدم")
        XCTAssertEqual(InvitesEngine.adminState(usedAt: nil, expiresAt: "2027-06-01T00:00:00Z",
                                                now: now), "متاح")
        XCTAssertEqual(InvitesEngine.adminState(usedAt: nil, expiresAt: "2026-01-01T00:00:00Z",
                                                now: now), "منتهي")
        // ١٣٧ — كود من غير تاريخ انتهاء لسه شغال: السيرفر بيقبله، فالشاشة ماينفعش تقول «منتهي»
        XCTAssertEqual(InvitesEngine.adminState(usedAt: nil, expiresAt: nil, now: now), "متاح")
        XCTAssertEqual(InvitesEngine.adminState(usedAt: nil, expiresAt: "مش تاريخ", now: now), "متاح")
    }

    func testTheRolesAreNamedTheWebAppsWay() {
        XCTAssertEqual(InvitesEngine.roleLabel("owner"), "مالك")
        XCTAssertEqual(InvitesEngine.roleLabel("deputy"), "نائب")
        XCTAssertEqual(InvitesEngine.roleLabel("officer"), "ضابط")
    }
}
