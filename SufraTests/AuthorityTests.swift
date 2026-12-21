import XCTest
@testable import Sufra

/// سيناريوهات بند النائب (١–٥) بالترتيب اللي في
/// `docs/scenarios/2026-12-19_deputy-and-last-manager.md`. سيناريوهات «آخر مسؤول» (٦–٨) موقوفة
/// بقرار ٢٠٢٦-١٢-١٩، ومكانها مش هنا.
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

    // ٦) نائب يحاول يفصل نائب تاني → يرفض (قرار طاهر ٢٠٢٦-١٢-٢١)
    func testADeputyCannotDischargeAnotherDeputy() {
        XCTAssertEqual(Authority.dischargeProblem(actor: "deputy", target: "deputy"),
                       Authority.deputyUntouchable)
    }

    // ٧) نائب يحاول يفصل نفسه → يرفض بنفس القاعدة
    //
    // الحارس على **الهدف** مش على الفاعل، و`actor == target` بيمر من نفس السطر. يعني نائب ما
    // يفصلش نفسه كمان — نفس اللي اتقرر لصاحب الكتيبة على نفسه.
    func testADeputyCannotDischargeHimself() {
        XCTAssertEqual(Authority.dischargeProblem(actor: "deputy", target: "deputy"),
                       Authority.deputyUntouchable)
        XCTAssertFalse(Authority.deputyUntouchable.isEmpty)
    }

    // ٨) صاحب الكتيبة لسه بيفصل نائب، والنائب لسه بيفصل ضابط — القاعدة الجديدة ماضيّقتش غير
    //    الحالة الوحيدة اللي اتقررت
    func testTheNewRuleDoesNotTouchTheAllowedCases() {
        XCTAssertNil(Authority.dischargeProblem(actor: "owner", target: "deputy"))
        XCTAssertNil(Authority.dischargeProblem(actor: "deputy", target: "officer"))
        XCTAssertEqual(Authority.dischargeProblem(actor: "officer", target: "deputy"),
                       Authority.notManager)
    }

    /// نفس الحارس من باب الإنجن — ده اللي بيحدّد `removable` في `MembersView.adminRows`، يعني
    /// ده اللي بيخفي زرار «فصل» وبيوري السبب. لو اتفرّق عن `Authority` الزرار هيرجع يبان.
    func testTheEnginePathHidesTheButtonForADeputyTarget() {
        XCTAssertEqual(InvitesEngine.dischargeProblem(actor: "deputy", role: "deputy",
                                                      linkedOfficer: false, found: true),
                       Authority.deputyUntouchable)
        XCTAssertNil(InvitesEngine.dischargeProblem(actor: "deputy", role: "officer",
                                                    linkedOfficer: false, found: true))
        XCTAssertNil(InvitesEngine.dischargeProblem(actor: "owner", role: "deputy",
                                                    linkedOfficer: false, found: true))
    }

    /// النداء المرفوض مش بيسيب أثر صامت: الرسالة موجودة ومفهومة، مش سلسلة فاضية.
    func testARefusalAlwaysSaysWhy() {
        XCTAssertFalse(Authority.ownerUntouchable.isEmpty)
        XCTAssertFalse(Authority.notManager.isEmpty)
        XCTAssertNotEqual(Authority.ownerUntouchable, Authority.notManager)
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

    /// المفصول هو الحالة الوحيدة اللي بتقفل الشاشات. أي قيمة تانية — بما فيها اللي لسه ما وصلتش —
    /// بتتعامل كـ`active`، زي `coalesce(status,'active')` على السيرفر بالحرف.
    func testDischargedIsTheOnlyStatusThatClosesTheScreens() {
        XCTAssertTrue(Authority.isDischarged("discharged"))
        XCTAssertFalse(Authority.isDischarged("active"))
        XCTAssertFalse(Authority.isDischarged(nil))
        XCTAssertFalse(Authority.isDischarged(""))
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
