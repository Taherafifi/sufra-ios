import XCTest
@testable import Sufra

/// تسليم الميس: نداء واحد، ومين ينفع يستلم، والرفض بيتقال بالعربي.
///
/// القاعدة: التسليم فوري من غير قبول، المستلم حسابه نشط، النواب بيفضلوا نواب، والكل أو مفيش.
/// «الكل أو مفيش» بتتحقق بإن النداء واحد — فالتست الأول هو ده.
final class HandoverTests: XCTestCase {

    private let me = "u-owner"
    private let them = "u-deputy"

    /// نداء واحد: مفيش مفتاح للدور ولا نداء تاني للحفظ. لو الشكل ده اتغيّر، «الكل أو مفيش» بتبقى نية.
    func testTheWholeHandoverIsOneCall() {
        let body = Handover.payload(to: them, base: 7, data: ["days": []])
        XCTAssertEqual(Set(body.keys), Handover.keys)
        XCTAssertEqual(body["p_to"] as? String, them)
        XCTAssertEqual(body["p_base"] as? Int, 7)
        XCTAssertNotNil(body["p_data"] as? [String: Any])
        XCTAssertNil(body["p_role"], "الدور بيتنقل جوّه النداء، مش بإشارة من التطبيق")
    }

    func testHandingToYourselfIsRefusedBeforeAnythingIsSent() {
        XCTAssertEqual(Handover.recipientProblem(userID: me, me: me, inBattalion: true),
                       Handover.selfTargetMessage)
    }

    func testAnAccountThatIsNotInTheBattalionIsRefused() {
        XCTAssertEqual(Handover.recipientProblem(userID: them, me: me, inBattalion: false),
                       Handover.recipientMissingMessage)
    }

    /// الحساب النشط في الكتيبة بيعدّي فحص التطبيق — ونشاطه نفسه فحص السيرفر.
    func testAnActiveAccountInTheBattalionPassesTheAppsOwnCheck() {
        XCTAssertNil(Handover.recipientProblem(userID: them, me: me, inBattalion: true))
    }

    /// المستلم المفصول: السيرفر بيرفضه، والتطبيق بيقول السبب بدل الرسالة الخام.
    func testADischargedRecipientIsRefusedWithItsOwnSentence() {
        let said = Handover.refusalMessage("hand_over_recipient_inactive")
        XCTAssertEqual(said, Handover.message(for: .recipientInactive))
        XCTAssertTrue(said!.contains("نشط"))
    }

    func testARecipientOutsideTheBattalionIsRefusedWithItsOwnSentence() {
        XCTAssertEqual(Handover.refusalMessage("hand_over_recipient_missing"),
                       Handover.recipientMissingMessage)
    }

    func testOnlyTheOwnerHandsOver() {
        XCTAssertEqual(Handover.refusalMessage("hand_over_caller_not_owner"),
                       Handover.message(for: .callerNotOwner))
    }

    /// حد تاني عدّل المستند قبل التسليم: مفيش حاجة اتغيّرت، والجملة بتقول يعمل إيه.
    func testAVersionConflictKeepsTheDocumentAndSaysSo() {
        XCTAssertEqual(Handover.refusalMessage("version_conflict"), Handover.staleMessage)
        XCTAssertEqual(Handover.refusalMessage("PT409"), Handover.staleMessage)
    }

    /// كل كود رفض ليه جملة عربية، ومفيش حرف لاتيني فيها — الرسالة الخام ما توصلش للشاشة.
    func testEveryRefusalHasAnArabicSentenceWithNoTechnicalText() {
        for refusal in Handover.Refusal.allCases {
            let said = Handover.message(for: refusal)
            XCTAssertFalse(said.isEmpty, "\(refusal.rawValue) ملهاش جملة")
            XCTAssertNil(said.rangeOfCharacter(from: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")),
                         "\(refusal.rawValue) جملتها فيها حروف لاتينية")
            XCTAssertEqual(Handover.refusalMessage(refusal.rawValue), said)
        }
    }

    /// رفض التطبيق ما بيعرفوش بيرجع nil، فاللي بينده بيستخدم جملته — مش بيتبلع ومش بيتقال بالغلط.
    func testARefusalTheAppDoesNotKnowIsNotSwallowed() {
        XCTAssertNil(Handover.refusalMessage("some_other_refusal"))
        XCTAssertNil(Handover.refusalMessage(""))
    }

    /// التسليم مش تخفيض دور: الحارس بتاع التخفيض بيرفض تنزيل دور صاحب الكتيبة، والتسليم بيمشّي
    /// على حارسه هو (شرط المستلم). لو الاتنين اتخلطوا، التسليم هيترفض دايماً.
    func testTheTransferIsNotBlockedByTheDemoteGuard() {
        XCTAssertNotNil(Authority.demoteProblem(actor: Authority.owner, target: Authority.owner),
                        "تنزيل دور صاحب الكتيبة من برّه التسليم ممنوع — وده المفروض يفضل")
        XCTAssertNil(Handover.recipientProblem(userID: them, me: me, inBattalion: true),
                     "التسليم لحساب نشط لازم يعدّي، وإلا الحارس بتاع التخفيض بيمنع البند كله")
    }

    // MARK: مين بينقل المسؤولية فعلاً

    /// صاحب الكتيبة بيسلّم لحساب موجود: النداء الواحد، والدور بيتنقل.
    func testTheOwnerHandingToAnAccountTransfersTheResponsibility() {
        XCTAssertEqual(Handover.route(callerRole: Authority.owner, recipientUserID: "u-deputy"),
                       .transfer(recipient: "u-deputy"))
    }

    /// النائب بيسلّم كاش: حركة بتتسجل، ومفيش نقل مسؤولية. السيرفر كان هيرفض النداء أصلاً.
    func testADeputyHandoverIsCashOnlyAndSaysSo() {
        XCTAssertEqual(Handover.route(callerRole: Authority.deputy, recipientUserID: "u-x"),
                       .documentOnly(Handover.notOwnerReason))
        XCTAssertEqual(Handover.route(callerRole: "officer", recipientUserID: nil),
                       .documentOnly(Handover.notOwnerReason))
    }

    /// المستلم اسم على الجدول من غير حساب: الكاش بيتسلم، والمسؤولية ما بتتنقلش — والجملة بتقول كده
    /// بدل ما تسيب صاحب الكتيبة فاكر إنه سلّم.
    func testAHandoverToANameWithNoAccountDoesNotMoveTheResponsibility() {
        XCTAssertEqual(Handover.route(callerRole: Authority.owner, recipientUserID: nil),
                       .documentOnly(Handover.noAccountReason))
        XCTAssertEqual(Handover.route(callerRole: Authority.owner, recipientUserID: ""),
                       .documentOnly(Handover.noAccountReason))
    }

    /// السببين اللي بيتقالوا للشخص لازم يفرّقوا: «مش صاحب الكتيبة» مش زي «المستلم مش حسابه».
    func testTheTwoReasonsAreDifferentSentences() {
        XCTAssertNotEqual(Handover.notOwnerReason, Handover.noAccountReason)
        if case .documentOnly(let why) = Handover.route(callerRole: Authority.deputy, recipientUserID: "u") {
            XCTAssertEqual(why, Handover.notOwnerReason)
        } else {
            XCTFail("النائب لازم يبقى حركة كاش بس")
        }
    }
}
