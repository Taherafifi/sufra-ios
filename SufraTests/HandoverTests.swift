import XCTest
@testable import Sufra

/// تسليم الميس: النداء اللي بينقل الدور، ومين ينفع يستلم، والرفض بيتقال بالعربي.
///
/// القاعدة: التسليم فوري من غير قبول، المستلم حسابه نشط، النواب بيفضلوا نواب، والكل أو مفيش.
/// المستند بيتكتب من `push` **قبل** النداء، والنداء بينقل الدور بس — فالشكل اللي بيتحقق هنا هو
/// شكل النداء نفسه (مفيش مفتاح للدور، والدور بيتنقل جوّه النداء).
final class HandoverTransferTests: XCTestCase {

    private let me = "u-owner"
    private let them = "u-deputy"

    /// شكل النداء: مفيش مفتاح للدور — الدور بيتنقل جوّه `hand_over`، مش بإشارة من التطبيق.
    /// (`p_data` بيفضل في التوقيع ومابيتقراش؛ المستند بيتكتب من `push` قبله.)
    func testTheRoleMovesInsideTheCallAndThereIsNoRoleKey() {
        let body = HandoverTransfer.payload(to: them, base: 7, data: ["days": []])
        XCTAssertEqual(Set(body.keys), HandoverTransfer.keys)
        XCTAssertEqual(body["p_to"] as? String, them)
        XCTAssertEqual(body["p_base"] as? Int, 7)
        XCTAssertNotNil(body["p_data"] as? [String: Any])
        XCTAssertNil(body["p_role"], "الدور بيتنقل جوّه النداء، مش بإشارة من التطبيق")
    }

    func testHandingToYourselfIsRefusedBeforeAnythingIsSent() {
        XCTAssertEqual(HandoverTransfer.recipientProblem(userID: me, me: me, inBattalion: true),
                       HandoverTransfer.selfTargetMessage)
    }

    func testAnAccountThatIsNotInTheBattalionIsRefused() {
        XCTAssertEqual(HandoverTransfer.recipientProblem(userID: them, me: me, inBattalion: false),
                       HandoverTransfer.recipientMissingMessage)
    }

    /// الحساب النشط في الكتيبة بيعدّي فحص التطبيق — ونشاطه نفسه فحص السيرفر.
    func testAnActiveAccountInTheBattalionPassesTheAppsOwnCheck() {
        XCTAssertNil(HandoverTransfer.recipientProblem(userID: them, me: me, inBattalion: true))
    }

    /// المستلم المفصول: السيرفر بيرفضه، والتطبيق بيقول السبب بدل الرسالة الخام.
    func testADischargedRecipientIsRefusedWithItsOwnSentence() {
        let said = HandoverTransfer.refusalMessage("hand_over_recipient_inactive")
        XCTAssertEqual(said, HandoverTransfer.afterSave(HandoverTransfer.message(for: .recipientInactive)))
        XCTAssertTrue(said!.contains("نشط"))
    }

    func testARecipientOutsideTheBattalionIsRefusedWithItsOwnSentence() {
        XCTAssertEqual(HandoverTransfer.refusalMessage("hand_over_recipient_missing"),
                       HandoverTransfer.afterSave(HandoverTransfer.recipientMissingMessage))
    }

    func testOnlyTheOwnerHandsOver() {
        XCTAssertEqual(HandoverTransfer.refusalMessage("hand_over_caller_not_owner"),
                       HandoverTransfer.afterSave(HandoverTransfer.message(for: .callerNotOwner)))
    }

    /// اللي بيسلّم حسابه مش نشط: الدور `owner` لوحده مش دليل إنه لسه ماسك الكتيبة، والسيرفر
    /// بيرفض بـ`hand_over_caller_inactive` — والتطبيق بيقولها بعربي بدل الكود.
    func testAnInactiveCallerIsRefusedWithItsOwnSentence() {
        let said = HandoverTransfer.refusalMessage("hand_over_caller_inactive")
        XCTAssertEqual(said, HandoverTransfer.afterSave(HandoverTransfer.message(for: .callerInactive)))
        XCTAssertTrue(said!.contains("مش نشط"))
    }

    /// الحساب اللي صاحب أكتر من كتيبة: السيرفر بيرفض بـ`hand_over_caller_ambiguous` بدل ما ياخد
    /// أول صف بالترتيب، والتطبيق بيقول السبب بعربي.
    func testAnOwnerOfTwoBattalionsIsRefusedWithItsOwnSentence() {
        let said = HandoverTransfer.refusalMessage("hand_over_caller_ambiguous")
        XCTAssertEqual(said, HandoverTransfer.afterSave(HandoverTransfer.message(for: .callerAmbiguous)))
        XCTAssertTrue(said!.contains("أكتر من كتيبة"))
    }

    /// حد تاني عدّل بعد الحفظ وقبل نقل الدور: المستند **اتسجل** والدور **ما اتنقلش**، والجملة
    /// بتقول كده وتقول يعمل إيه. (قبل جسم `hand_over` الجديد كان الحفظ جوّه الـRPC، فكانت
    /// «مفيش حاجة اتغيّرت» صح — بقت غلط.)
    func testAVersionConflictKeepsTheSavedDocumentAndSaysTheRoleDidNotMove() {
        XCTAssertEqual(HandoverTransfer.refusalMessage("version_conflict"),
                       HandoverTransfer.roleNotMovedMessage)
        XCTAssertEqual(HandoverTransfer.refusalMessage("PT409"),
                       HandoverTransfer.roleNotMovedMessage)
        XCTAssertNotEqual(HandoverTransfer.refusalMessage("version_conflict"),
                          HandoverTransfer.staleMessage)
    }

    /// كل كود رفض ليه جملة عربية، ومفيش حرف لاتيني فيها — الرسالة الخام ما توصلش للشاشة.
    func testEveryRefusalHasAnArabicSentenceWithNoTechnicalText() {
        for refusal in HandoverTransfer.Refusal.allCases {
            let said = HandoverTransfer.message(for: refusal)
            XCTAssertFalse(said.isEmpty, "\(refusal.rawValue) ملهاش جملة")
            XCTAssertNil(said.rangeOfCharacter(from: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")),
                         "\(refusal.rawValue) جملتها فيها حروف لاتينية")
            // الرفض اللي جاي من السيرفر بيجي بعد الحفظ، فجملته هي السبب + الحقيقة
            XCTAssertEqual(HandoverTransfer.refusalMessage(refusal.rawValue),
                           HandoverTransfer.afterSave(said))
        }
    }

    /// رفض التطبيق ما بيعرفوش بيرجع nil، فاللي بينده بيستخدم جملته — مش بيتبلع ومش بيتقال بالغلط.
    func testARefusalTheAppDoesNotKnowIsNotSwallowed() {
        XCTAssertNil(HandoverTransfer.refusalMessage("some_other_refusal"))
        XCTAssertNil(HandoverTransfer.refusalMessage(""))
    }

    /// التسليم مش تخفيض دور: الحارس بتاع التخفيض بيرفض تنزيل دور صاحب الكتيبة، والتسليم بيمشّي
    /// على حارسه هو (شرط المستلم). لو الاتنين اتخلطوا، التسليم هيترفض دايماً.
    func testTheTransferIsNotBlockedByTheDemoteGuard() {
        XCTAssertNotNil(Authority.demoteProblem(actor: Authority.owner, target: Authority.owner),
                        "تنزيل دور صاحب الكتيبة من برّه التسليم ممنوع — وده المفروض يفضل")
        XCTAssertNil(HandoverTransfer.recipientProblem(userID: them, me: me, inBattalion: true),
                     "التسليم لحساب نشط لازم يعدّي، وإلا الحارس بتاع التخفيض بيمنع البند كله")
    }

    // MARK: مين بينقل المسؤولية فعلاً

    /// صاحب الكتيبة بيسلّم لحساب موجود: النداء الواحد، والدور بيتنقل.
    func testTheOwnerHandingToAnAccountTransfersTheResponsibility() {
        XCTAssertEqual(HandoverTransfer.route(callerRole: Authority.owner, recipientUserID: "u-deputy"),
                       .transfer(recipient: "u-deputy"))
    }

    /// النائب بيسلّم كاش: حركة بتتسجل، ومفيش نقل مسؤولية. السيرفر كان هيرفض النداء أصلاً.
    func testADeputyHandoverIsCashOnlyAndSaysSo() {
        XCTAssertEqual(HandoverTransfer.route(callerRole: Authority.deputy, recipientUserID: "u-x"),
                       .documentOnly(HandoverTransfer.notOwnerReason))
        XCTAssertEqual(HandoverTransfer.route(callerRole: "officer", recipientUserID: nil),
                       .documentOnly(HandoverTransfer.notOwnerReason))
    }

    /// المستلم اسم على الجدول من غير حساب: الكاش بيتسلم، والمسؤولية ما بتتنقلش — والجملة بتقول كده
    /// بدل ما تسيب صاحب الكتيبة فاكر إنه سلّم.
    func testAHandoverToANameWithNoAccountDoesNotMoveTheResponsibility() {
        XCTAssertEqual(HandoverTransfer.route(callerRole: Authority.owner, recipientUserID: nil),
                       .documentOnly(HandoverTransfer.noAccountReason))
        XCTAssertEqual(HandoverTransfer.route(callerRole: Authority.owner, recipientUserID: ""),
                       .documentOnly(HandoverTransfer.noAccountReason))
    }

    /// السببين اللي بيتقالوا للشخص لازم يفرّقوا: «مش صاحب الكتيبة» مش زي «المستلم مش حسابه».
    /// قرار طاهر (٢٠ ديسمبر): اللي سلّم ضابط عادي، مش نائب. الجملة اللي بتظهر له لازم تقول كده،
    /// وتطمّن إن النواب الموجودين ما اتلمسوش. التست ده بيقري النص نفسه، لأن تست الشاشة ناسخه بإيده.
    func testTheNoticeAfterHandoverSaysOfficerAndLeavesDeputiesAlone() {
        let notice = HandoverTransfer.doneNotice
        XCTAssertEqual(notice,
                       "الميس اتسلّم، والمسؤولية بقت على اللي استلم. انت دلوقتي ضابط عادي، والنواب زي ما هما.")
        XCTAssertTrue(notice.contains("ضابط"), "الجملة لازم تقول إنه ضابط")
        XCTAssertFalse(notice.contains("انت دلوقتي نائب"),
                       "الجملة القديمة كانت بتقول نائب، والقرار إنه ضابط")
    }

    func testTheTwoReasonsAreDifferentSentences() {
        XCTAssertNotEqual(HandoverTransfer.notOwnerReason, HandoverTransfer.noAccountReason)
        if case .documentOnly(let why) = HandoverTransfer.route(callerRole: Authority.deputy, recipientUserID: "u") {
            XCTAssertEqual(why, HandoverTransfer.notOwnerReason)
        } else {
            XCTFail("النائب لازم يبقى حركة كاش بس")
        }
    }
}
