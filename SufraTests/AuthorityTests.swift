import XCTest
@testable import Sufra

/// السيناريوهات الثمانية اللي طلبها طاهر، والترتيب هنا هو ترتيبها في
/// `docs/scenarios/2026-12-19_deputy-and-last-manager.md`.
final class AuthorityTests: XCTestCase {

    // ١) نائب يفصل ضابط عادي → ينجح
    func testADeputyDischargesAnOfficer() {
        XCTAssertNil(Authority.dischargeProblem(actor: "deputy", target: "officer"))
    }

    // ٢) نائب يحاول يفصل صاحب الكتيبة → يرفض
    func testADeputyCannotDischargeTheOwner() {
        XCTAssertEqual(Authority.dischargeProblem(actor: "deputy", target: "owner"),
                       Authority.ownerUntouchable)
    }

    // ٣) نائب يحاول يخفّض دور صاحب الكتيبة → يرفض
    func testADeputyCannotDemoteTheOwner() {
        XCTAssertEqual(Authority.demoteProblem(actor: "deputy", target: "owner"),
                       Authority.ownerUntouchable)
    }

    // ٤) نائب يحاول يشيل صاحب الكتيبة من الكتيبة → يرفض
    func testADeputyCannotRemoveTheOwnerFromTheBattalion() {
        XCTAssertEqual(Authority.removeFromBattalionProblem(actor: "deputy", target: "owner"),
                       Authority.ownerUntouchable)
    }

    // ٥) صاحب الكتيبة يفصل نائب → ينجح
    func testTheOwnerDischargesADeputy() {
        XCTAssertNil(Authority.dischargeProblem(actor: "owner", target: "deputy"))
        XCTAssertNil(Authority.dischargeProblem(actor: "owner", target: "officer"))
    }

    // ٦) آخر مسؤول يحاول يمسح حسابه → يرفض
    func testTheLastManagerCannotDeleteHisAccount() {
        XCTAssertEqual(Authority.accountDeletionProblem(role: "owner", managersInBattalion: 1),
                       Authority.lastManagerRefusal)
        XCTAssertEqual(Authority.accountDeletionProblem(role: "deputy", managersInBattalion: 1),
                       Authority.lastManagerRefusal,
                       "a deputy on his own is just as stuck as an owner on his own")
    }

    // ٧) آخر مسؤول يعيّن نائب، وبعدها يمسح حسابه → ينجح
    func testTheLastManagerWhoAppointedADeputyCanDelete() {
        XCTAssertNil(Authority.accountDeletionProblem(role: "owner", managersInBattalion: 2))
    }

    // ٨) كتيبة فيها صاحب ونائب: صاحب الكتيبة يمسح حسابه → ينجح، والنائب كمان
    func testAManagerWithAnotherManagerCanDelete() {
        XCTAssertNil(Authority.accountDeletionProblem(role: "owner", managersInBattalion: 2))
        XCTAssertNil(Authority.accountDeletionProblem(role: "deputy", managersInBattalion: 2))
    }

    /// الضابط مش مسؤول، فمفيش حاجة بتمسك حذف حسابه، وعدد المسؤولين ما بيفرقش معاه.
    func testAnOfficerIsNeverHeldBack() {
        XCTAssertNil(Authority.accountDeletionProblem(role: "officer", managersInBattalion: 1))
        XCTAssertNil(Authority.accountDeletionProblem(role: "officer", managersInBattalion: 7))
    }

    /// العدد لسه ما اتقراش: التطبيق ما بيمنعش، والسيرفر هو اللي بيرفض.
    func testAnUnreadCountDoesNotBlockLocally() {
        XCTAssertNil(Authority.accountDeletionProblem(role: "owner", managersInBattalion: nil))
        XCTAssertNil(Authority.accountDeletionProblem(role: nil, managersInBattalion: nil))
    }

    /// النداء المرفوض مش بيسيب أثر صامت: الرسالة موجودة ومفهومة، مش سلسلة فاضية.
    func testARefusalAlwaysSaysWhy() {
        XCTAssertFalse(Authority.ownerUntouchable.isEmpty)
        XCTAssertFalse(Authority.lastManagerRefusal.isEmpty)
        XCTAssertFalse(Authority.notManager.isEmpty)
        XCTAssertNotEqual(Authority.ownerUntouchable, Authority.lastManagerRefusal)
    }

    /// دور مش معروف — ولا دور لسه ما اتقراش — مش مسؤول. قبل الإصلاح `role != "officer"` كانت
    /// بتعدّي أي نص كمسؤول.
    func testOnlyTheTwoManagerRolesAreManagers() {
        XCTAssertTrue(Authority.isManager("owner"))
        XCTAssertTrue(Authority.isManager("deputy"))
        XCTAssertFalse(Authority.isManager("officer"))
        XCTAssertFalse(Authority.isManager(""))
        XCTAssertFalse(Authority.isManager(nil))
        XCTAssertFalse(Authority.isManager("OWNER"))
        XCTAssertFalse(Authority.isManager("admin"))
    }

    /// ضابط عادي ما بيفصلش حد، ولو حاول يوصل للنداء من بره الشاشة.
    func testAnOfficerCannotTouchAnyone() {
        XCTAssertEqual(Authority.dischargeProblem(actor: "officer", target: "officer"),
                       Authority.notManager)
        XCTAssertEqual(Authority.dischargeProblem(actor: nil, target: "officer"),
                       Authority.notManager)
    }

    /// نائب يفصل نائب: «زي المالك بالظبط» ما عدا صاحب الكتيبة. مكتوب في المستند كقراءة، مش كنص.
    func testADeputyCanDischargeAnotherDeputy() {
        XCTAssertNil(Authority.dischargeProblem(actor: "deputy", target: "deputy"))
    }

    /// مفتوح: الطلب قال «النائب ما يخفّضش دور صاحب الكتيبة»، وما قالش حاجة عن صاحب الكتيبة اللي
    /// بيخفّض دوره بنفسه.
    ///
    /// اخترت الأضيق: ممنوع كمان. السبب إن التخفيض من نفسه بيسيب الكتيبة من غير صاحب، وده أسوأ من
    /// إننا نرفض ونقول السبب. مش قرار نهائي — لو طاهر قال مسموح، بيتغيّر في `Authority` وبس،
    /// والاختبار ده بيتقلب معاه.
    func testTheOwnerCannotDemoteHimselfEither() {
        XCTAssertEqual(Authority.demoteProblem(actor: "owner", target: "owner"),
                       Authority.ownerUntouchable)
        XCTAssertEqual(Authority.dischargeProblem(actor: "owner", target: "owner"),
                       Authority.ownerUntouchable,
                       "and he cannot discharge himself out of his own battalion")
    }
}
