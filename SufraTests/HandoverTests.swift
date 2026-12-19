import XCTest
@testable import Sufra

/// تسليم الميس: نداء واحد، ومين ينفع يستلم، والرفض بيتقال بالعربي.
///
/// القاعدة: التسليم فوري من غير قبول، المستلم حسابه نشط، النواب بيفضلوا نواب، والكل أو مفيش.
/// «الكل أو مفيش» بتتحقق بإن النداء واحد — فالتست الأول هو ده.
final class HandoverTransferTests: XCTestCase {

    private let me = "u-owner"
    private let them = "u-deputy"

    /// نداء واحد: مفيش مفتاح للدور ولا نداء تاني للحفظ. لو الشكل ده اتغيّر، «الكل أو مفيش» بتبقى نية.
    func testTheWholeHandoverIsOneCall() {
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
        XCTAssertEqual(said, HandoverTransfer.message(for: .recipientInactive))
        XCTAssertTrue(said!.contains("نشط"))
    }

    func testARecipientOutsideTheBattalionIsRefusedWithItsOwnSentence() {
        XCTAssertEqual(HandoverTransfer.refusalMessage("hand_over_recipient_missing"),
                       HandoverTransfer.recipientMissingMessage)
    }

    func testOnlyTheOwnerHandsOver() {
        XCTAssertEqual(HandoverTransfer.refusalMessage("hand_over_caller_not_owner"),
                       HandoverTransfer.message(for: .callerNotOwner))
    }

    /// حد تاني عدّل المستند قبل التسليم: مفيش حاجة اتغيّرت، والجملة بتقول يعمل إيه.
    func testAVersionConflictKeepsTheDocumentAndSaysSo() {
        XCTAssertEqual(HandoverTransfer.refusalMessage("version_conflict"), HandoverTransfer.staleMessage)
        XCTAssertEqual(HandoverTransfer.refusalMessage("PT409"), HandoverTransfer.staleMessage)
    }

    /// كل كود رفض ليه جملة عربية، ومفيش حرف لاتيني فيها — الرسالة الخام ما توصلش للشاشة.
    func testEveryRefusalHasAnArabicSentenceWithNoTechnicalText() {
        for refusal in HandoverTransfer.Refusal.allCases {
            let said = HandoverTransfer.message(for: refusal)
            XCTAssertFalse(said.isEmpty, "\(refusal.rawValue) ملهاش جملة")
            XCTAssertNil(said.rangeOfCharacter(from: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")),
                         "\(refusal.rawValue) جملتها فيها حروف لاتينية")
            XCTAssertEqual(HandoverTransfer.refusalMessage(refusal.rawValue), said)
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
        XCTAssertEqual(HandoverTransfer.route(kind: .responsibility, callerRole: Authority.owner,
                                              recipientUserID: "u-deputy"),
                       .transfer(recipient: "u-deputy"))
    }

    /// النائب بيسلّم كاش: حركة بتتسجل، ومفيش نقل مسؤولية. السيرفر كان هيرفض النداء أصلاً.
    func testADeputyHandoverIsCashOnlyAndSaysSo() {
        XCTAssertEqual(HandoverTransfer.route(kind: .responsibility, callerRole: Authority.deputy,
                                              recipientUserID: "u-x"),
                       .documentOnly(HandoverTransfer.notOwnerReason))
        XCTAssertEqual(HandoverTransfer.route(kind: .responsibility, callerRole: "officer",
                                              recipientUserID: nil),
                       .documentOnly(HandoverTransfer.notOwnerReason))
    }

    /// المستلم اسم على الجدول من غير حساب: الكاش بيتسلم، والمسؤولية ما بتتنقلش — والجملة بتقول كده
    /// بدل ما تسيب صاحب الكتيبة فاكر إنه سلّم.
    func testAHandoverToANameWithNoAccountDoesNotMoveTheResponsibility() {
        XCTAssertEqual(HandoverTransfer.route(kind: .responsibility, callerRole: Authority.owner,
                                              recipientUserID: nil),
                       .documentOnly(HandoverTransfer.noAccountReason))
        XCTAssertEqual(HandoverTransfer.route(kind: .responsibility, callerRole: Authority.owner,
                                              recipientUserID: ""),
                       .documentOnly(HandoverTransfer.noAccountReason))
    }

    /// السببين اللي بيتقالوا للشخص لازم يفرّقوا: «مش صاحب الكتيبة» مش زي «المستلم مش حسابه».
    func testTheTwoReasonsAreDifferentSentences() {
        XCTAssertNotEqual(HandoverTransfer.notOwnerReason, HandoverTransfer.noAccountReason)
        if case .documentOnly(let why) = HandoverTransfer.route(kind: .responsibility,
                                                                callerRole: Authority.deputy,
                                                                recipientUserID: "u") {
            XCTAssertEqual(why, HandoverTransfer.notOwnerReason)
        } else {
            XCTFail("النائب لازم يبقى حركة كاش بس")
        }
    }

    // MARK: الاختيار الصريح — البند ١١٧

    /// التسليم الكاش ما بينقلش مسؤولية أبدًا، حتى لو اللي بيسلّم صاحب الكتيبة والمستلم عنده حساب.
    func testACashHandoverNeverMovesTheResponsibility() {
        XCTAssertEqual(HandoverTransfer.route(kind: .cash, callerRole: Authority.owner,
                                              recipientUserID: "u-deputy"),
                       .documentOnly(HandoverTransfer.cashOnlyReason))
        XCTAssertEqual(HandoverTransfer.route(kind: .cash, callerRole: Authority.deputy,
                                              recipientUserID: "u-x"),
                       .documentOnly(HandoverTransfer.cashOnlyReason))
    }

    /// ونقل المسؤولية ما بيحصلش إلا لما يتطلب صريح.
    func testTheResponsibilityMovesOnlyWhenItIsAskedFor() {
        XCTAssertEqual(HandoverTransfer.route(kind: .responsibility, callerRole: Authority.owner,
                                              recipientUserID: "u-deputy"),
                       .transfer(recipient: "u-deputy"))
        XCTAssertEqual(HandoverTransfer.route(kind: .responsibility, callerRole: Authority.deputy,
                                              recipientUserID: "u-deputy"),
                       .documentOnly(HandoverTransfer.notOwnerReason))
        XCTAssertEqual(HandoverTransfer.route(kind: .responsibility, callerRole: Authority.owner,
                                              recipientUserID: nil),
                       .documentOnly(HandoverTransfer.noAccountReason))
    }

    /// التأكيد بيسمّي المستلم وبيمسّم اللي هيحصل: «انت تبقى ضابط عادي». مفيش تأكيد مبهم،
    /// ومفيش «تبقى نائب» — القاعدة اتصلّحت ٩:٠٦ م.
    func testTheConfirmationNamesTheRecipientAndTheConsequence() {
        let text = HandoverTransfer.confirmText(for: .responsibility, to: "محمود")
        XCTAssertTrue(text.contains("محمود"))
        XCTAssertTrue(text.contains("ضابط عادي"))
        XCTAssertFalse(text.contains("تبقى نائب"), "اللي سلّم مابيبقاش نائب: " + text)
        let cash = HandoverTransfer.confirmText(for: .cash, to: "محمود")
        XCTAssertTrue(cash.contains("محمود"))
        XCTAssertFalse(cash.contains("ضابط عادي"), "الكاش ما بيغيّرش الدور، والجملة ما تقولش إنه بيغيّره")
    }

    /// القاعدة اللي صحّحها طاهر ٩:٠٦ م، تلات أدوار بأسمائها بعد التسليم:
    /// اللي سلّم = ضابط عادي · المستلم = مسؤول الكتيبة · نائب كان موجود قبل التسليم = لسه نائب.
    func testTheThreeRolesAfterTheHandoverByName() {
        let before = ["سالم": Authority.owner, "محمود": Authority.officer, "هدى": Authority.deputy]
        let after = HandoverTransfer.rolesAfter(before, caller: "سالم", recipient: "محمود")
        XCTAssertEqual(after["سالم"], Authority.officer, "اللي سلّم يبقى ضابط عادي مش نائب")
        XCTAssertEqual(after["محمود"], Authority.owner, "المستلم يبقى مسؤول الكتيبة")
        XCTAssertEqual(after["هدى"], Authority.deputy, "النواب اللي كانوا قبل التسليم ما بيتلمسوش")
        XCTAssertEqual(after.count, before.count, "مفيش حد اتضاف ولا اتشال")
    }

    /// الاعتراض الأول: الجملة كانت بتسمّي المستلم والدور وبس، والمبلغ اللي بيتسلّم ما كانش فيها
    /// خالص. دلوقتي النوع بيتقال بالنص، والمبلغ بيتقال بالنص، ولو المبلغ لسه ما اتكتبش الجملة
    /// بتقول كده بدل ما تفترض رقم من «المفروض في إيده».
    func testTheConfirmationSaysTheAmountAndWhichOfTheTwoIsMoving() {
        let cash = HandoverTransfer.confirmText(for: .cash, to: "محمود", amount: "4,500")
        XCTAssertTrue(cash.hasPrefix("تسليم كاش: "), cash)
        XCTAssertTrue(cash.contains("4,500"), cash)
        XCTAssertTrue(cash.contains("المبلغ اللي بيتسلّم"), cash)

        let full = HandoverTransfer.confirmText(for: .responsibility, to: "محمود", amount: "4,500")
        XCTAssertTrue(full.hasPrefix("تسليم المسؤولية: "), full)
        XCTAssertTrue(full.contains("4,500"), full)
        XCTAssertTrue(full.contains("محمود"), full)

        for kind in HandoverTransfer.Kind.allCases {
            let blank = HandoverTransfer.confirmText(for: kind, to: "محمود")
            XCTAssertTrue(blank.contains("لسه ما اتكتبش"), blank)
            XCTAssertFalse(blank.contains("4,500"), blank)
        }
    }

    /// الجملة بتقول اللي هيحصل لكل واحد بالترتيب اللي السيرفر بيكتبه: اللي سلّم ينزل ضابط عادي،
    /// والمستلم ياخد بعده، والنواب ما بيتلمسوش. التست بيقفل التلاتة: النوعين، والمبلغ، والتلات أدوار.
    func testTheConfirmationNamesBothRolesInTheOrderTheServerWritesThem() {
        let full = HandoverTransfer.confirmText(for: .responsibility, to: "محمود", amount: "0")
        let callerFirst = full.range(of: "انت تبقى ضابط عادي")
        let recipientAfter = full.range(of: "محمود يبقى مسؤول الكتيبة")
        XCTAssertNotNil(callerFirst, full)
        XCTAssertNotNil(recipientAfter, full)
        if let a = callerFirst, let b = recipientAfter {
            XCTAssertTrue(a.lowerBound < b.lowerBound, "اللي سلّم بينزل الأول، والمستلم بياخد بعده: " + full)
        }
    }

    /// النوعين ليهم اسمين على الشاشة، مش كلمة واحدة.
    func testTheTwoKindsHaveTwoNames() {
        XCTAssertEqual(HandoverTransfer.Kind.cash.title, "تسليم كاش")
        XCTAssertEqual(HandoverTransfer.Kind.responsibility.title, "تسليم المسؤولية")
        XCTAssertEqual(HandoverTransfer.Kind.allCases.count, 2)
    }

    /// §٢٧ (تسليم اللي في الإيد) بيمرّ على نفس القاعدة بالنوع الكاش: مفيش تركيبة بتحوّله لنقل ملكية.
    func testTheCustodyHandoverCanNeverBecomeATransfer() {
        for role in [Authority.owner, Authority.deputy, Authority.officer, ""] {
            for recipient in [nil, "", "u-any"] {
                if case .transfer = HandoverTransfer.route(kind: .cash, callerRole: role,
                                                           recipientUserID: recipient) {
                    XCTFail("تسليم كاش اتحوّل لنقل مسؤولية: \(role) / \(recipient ?? "nil")")
                }
            }
        }
    }
}
