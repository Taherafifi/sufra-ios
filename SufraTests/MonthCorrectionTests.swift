import XCTest
@testable import Sufra

/// الباب الأول — الدفعة التانية، النقطة ٣: سطر «تصحيح شهر مقفول».
///
/// فلوس بس مش كميات · في الشهر الجديد بوسمه · الرقم بيعدّي على `BalanceEngine.accounts` والرقم
/// اللي بيتقاس `AccountRow.standing` · المتصفّى دين باسمه في `offGone` بلا توزيع · للمالك والنائب
/// بس · والغلط بسطر عكسي مش مسح.
/// المرجع: ورقة `#exkzxk` بند ٣ (المعتمد `#rrftal`) وبريف `#qyxkow`.
final class MonthCorrectionTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8))
        return try XCTUnwrap(object as? [String: Any])
    }

    private func decode(_ raw: [String: Any]) throws -> BattalionData {
        let data = try JSONSerialization.data(withJSONObject: raw)
        return try JSONDecoder().decode(BattalionData.self, from: data)
    }

    /// مستند مقفول: الفترة المفتوحة 4، والشهر 3 اتقفل، وعليه ضابطين.
    private func closed(_ extra: String = "") throws -> [String: Any] {
        try raw("""
        {"per":4, "perStart":"2026-12-01", "locked":true, "fee":100,
         "closeUndo":{"st":"{}","per":3,"label":"شهر 3","at":1},
         "officers":[{"id":"o1","name":"محمود","req":100},{"id":"o2","name":"سيد","req":100}]
         \(extra)}
        """)
    }

    private func standing(_ raw: [String: Any], _ id: String) throws -> Double {
        let accounts = BalanceEngine.accounts(try decode(raw))
        return accounts.rows.first(where: { $0.officerID == id })?.standing ?? 0
    }

    private func draft(_ amount: Double = 100, reason: String = "غلطة ترحيل",
                       officer: String = "o1", reversal: Bool = false) -> MonthCorrection.Draft {
        var d = MonthCorrection.Draft()
        d.month = 3
        d.amount = amount
        d.reason = reason
        d.officerID = officer
        d.reversal = reversal
        return d
    }

    private func written(_ outcome: MonthCorrection.Outcome) -> (doc: [String: Any], log: String)? {
        if case .written(let doc, let log) = outcome { return (doc, log) }
        return nil
    }

    private func refusal(_ outcome: MonthCorrection.Outcome) -> String? {
        if case .refused(let why) = outcome { return why }
        return nil
    }

    // MARK: - الرقم بيتحرك فعلًا

    /// التصحيح بيزوّد `standing` بالمبلغ بالظبط — يعني عدّى على `officerDues` → `opening` → `total`.
    func testTheCorrectionMovesTheOfficersStanding() throws {
        let before = try closed()
        let out = MonthCorrection.written(before, draft: draft(100), isManager: true)
        guard let result = written(out) else { return XCTFail("التصحيح ما اتكتبش") }
        let was = try standing(before, "o1")
        let now = try standing(result.doc, "o1")
        XCTAssertEqual(now - was, 100, accuracy: 0.001, "الرقم اتحرك بالمبلغ")
        XCTAssertEqual(try standing(result.doc, "o2"), try standing(before, "o2"),
                       "ضابط تاني ما اتلمسش")
    }

    /// السطر بيحمل الشهر والسبب ومين عليه، وبيتكتب في الشهر الجديد (مش في المقفول).
    func testTheLineCarriesTheMonthTheReasonAndWho() throws {
        let out = MonthCorrection.written(try closed(), draft: draft(250, reason: "غلطة ترحيل"),
                                          isManager: true)
        guard let result = written(out) else { return XCTFail("ما اتكتبش") }
        let row = ((result.doc["odue"] as? [[String: Any]]) ?? []).last ?? [:]
        XCTAssertEqual(row["o"] as? String, "o1")
        XCTAssertEqual(row["a"] as? Double, 250)
        XCTAssertEqual(row["why"] as? String, "غلطة ترحيل")
        XCTAssertEqual(row["per"] as? Double, 3)
        XCTAssertTrue(result.log.contains("تصحيح شهر مقفول"))
        XCTAssertTrue(result.log.contains("شهر 3"))
        XCTAssertTrue(result.log.contains("غلطة ترحيل"))
        XCTAssertTrue(result.log.contains("محمود"))
    }

    /// الغلط بيتصلح بسطر عكسي: المبلغ بالسالب بيرجّع الرقم زي ما كان، والسطرين بيفضلوا.
    func testAReversingRowPutsTheFigureBack() throws {
        let before = try closed()
        let first = MonthCorrection.written(before, draft: draft(100), isManager: true)
        guard let one = written(first) else { return XCTFail("الأول ما اتكتبش") }
        let second = MonthCorrection.written(one.doc,
                                             draft: draft(-100, reason: "عكس التصحيح", reversal: true),
                                             isManager: true)
        guard let two = written(second) else { return XCTFail("العكسي ما اتكتبش") }
        XCTAssertEqual(try standing(two.doc, "o1"), try standing(before, "o1"), accuracy: 0.001)
        XCTAssertEqual((two.doc["odue"] as? [[String: Any]])?.count, 2, "السطرين ظاهرين، مفيش مسح")
    }

    // MARK: - المتصفّى

    /// نصيب المتصفّى دين باسمه في «مشيوا وعليهم رصيد»، ومحدش بياخد نصيبه.
    func testADepartedMansShareBecomesANamedDebtWithoutDistribution() throws {
        let before = try closed()
        var d = MonthCorrection.Draft()
        d.month = 3
        d.amount = 300
        d.reason = "نصيب متصفّى"
        d.departedName = "سيد"
        let out = MonthCorrection.written(before, draft: d, isManager: true)
        guard let result = written(out) else { return XCTFail("ما اتكتبش") }
        let gone = (result.doc["offGone"] as? [[String: Any]]) ?? []
        XCTAssertEqual(gone.count, 1)
        XCTAssertEqual(gone.first?["who"] as? String, "سيد", "الاسم في `who` مش في حقل رقم")
        XCTAssertEqual(gone.first?["a"] as? Double, 300)
        XCTAssertEqual(try standing(result.doc, "o1"), try standing(before, "o1"), accuracy: 0.001,
                       "مافيش توزيع على الضباط")
        XCTAssertEqual(try standing(result.doc, "o2"), try standing(before, "o2"), accuracy: 0.001)
    }


    // MARK: - عيب ١ في `#mhil55`: الدين ما كانش بيدخل الإجمالي

    private func departedDraft(_ amount: Double = 300, reason: String = "نصيب متصفّى",
                               name: String = "سيد") -> MonthCorrection.Draft {
        var d = MonthCorrection.Draft()
        d.month = 3
        d.amount = amount
        d.reason = reason
        d.departedName = name
        return d
    }

    /// دين المتصفّى لازم يدخل `BalanceEngine.departedOwed`. النوع اللي بيتعدّ هناك هو `debt` بس،
    /// فسطر مكتوب بوسم تاني كان بيتكتب ومابيدخلش الرصيد أبدًا.
    func testTheDepartedMansDebtIsCountedInDepartedOwed() throws {
        let before = try closed()
        guard let result = written(MonthCorrection.written(before, draft: departedDraft(),
                                                           isManager: true)) else {
            return XCTFail("ما اتكتبش")
        }
        let row = ((result.doc["offGone"] as? [[String: Any]]) ?? []).last ?? [:]
        XCTAssertEqual(row["how"] as? String, "debt", "النوع اللي departedOwed بيعدّه")
        let was = BalanceEngine.departedOwed(try decode(before))
        let now = BalanceEngine.departedOwed(try decode(result.doc))
        XCTAssertEqual(now - was, 300, accuracy: 0.001,
                       "السطر لازم يزوّد «اللي على ضابط مشي» بالمبلغ")
    }

    /// والسطر لسه معروف عند بوابة الشهر المقفول كسطر تصحيح: وسمه بقى السبب (`why`) مش `how`.
    func testTheDepartedLineIsStillACorrectionForTheClosedMonthGate() throws {
        let before = try closed()
        guard let result = written(MonthCorrection.written(before, draft: departedDraft(),
                                                           isManager: true)) else {
            return XCTFail("ما اتكتبش")
        }
        XCTAssertNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: result.doc),
                     "سطر التصحيح بيمرّ بالاسم على بوابة الشهر المقفول")
    }


    // MARK: - عيب ٢ في `#mhil55`: الاسم في حقل رقم

    /// `dep` حقل **رقم** (رقم الضابط اللي مشي)، والاسم مكانه `who` — اللي الشاشة بتقرا منه.
    /// الاسم كان بيتكتب في `dep`، فالحقل الرقمي بيبقى نص والاسم بيضيع.
    func testTheDepartedLineKeepsTheNameOutOfTheNumberField() throws {
        let before = try closed()
        var d = MonthCorrection.Draft()
        d.month = 3
        d.amount = 300
        d.reason = "نصيب متصفّى"
        d.departedName = "سيد"
        guard let result = written(MonthCorrection.written(before, draft: d, isManager: true)) else {
            return XCTFail("ما اتكتبش")
        }
        let row = ((result.doc["offGone"] as? [[String: Any]]) ?? []).last ?? [:]
        XCTAssertEqual(row["who"] as? String, "سيد", "الاسم في `who`")
        XCTAssertTrue(row["dep"] is Double || row["dep"] is Int,
                      "`dep` حقل رقم، مش اسم")
        let decoded = try decode(result.doc)
        XCTAssertEqual(decoded.gone.count, 1, "السطر مايتشالش وهو بيتقرا")
        XCTAssertEqual(decoded.gone.first?.amount ?? 0, 300, accuracy: 0.001)
    }

    // MARK: - الرفض بالاسم

    /// أي محاولة تصحح كمية تترفض بالاسم، والمستند ما بيتغيّرش.
    func testACorrectionThatTouchesAQuantityIsRefused() throws {
        var d = draft(100)
        d.quantity = "١٢ كجم أرز بدل ١٠"
        let out = MonthCorrection.written(try closed(), draft: d, isManager: true)
        let why = refusal(out)
        XCTAssertNotNil(why)
        XCTAssertTrue((why ?? "").contains("كميات"), "الرفض بيسمّي الكمية: \(why ?? "")")
        XCTAssertNil(written(out))
    }

    /// اللي مش مالك ولا نائب بيترفض بجملة السلطة الموجودة.
    func testAManWhoIsNotAManagerIsRefused() throws {
        let out = MonthCorrection.written(try closed(), draft: draft(100), isManager: false)
        XCTAssertEqual(refusal(out), Authority.notManager)
    }

    /// من غير سبب أو بمبلغ صفر مفيش سطر.
    func testTheLineNeedsAReasonAndAnAmount() throws {
        XCTAssertNotNil(refusal(MonthCorrection.written(try closed(), draft: draft(100, reason: " "),
                                                        isManager: true)))
        XCTAssertNotNil(refusal(MonthCorrection.written(try closed(), draft: draft(0),
                                                        isManager: true)))
    }

    /// السالب مسموح في السطر العكسي بس (قرار، مصدره مش ممسوك): أي سطر تصحيح تاني بيسأل عن
    /// موجب، والسطر العكسي بيسأل عن سالب — والاتنين بالاسم.
    func testANegativeCorrectionIsRefusedUnlessItIsAReversal() throws {
        let why = refusal(MonthCorrection.written(try closed(), draft: draft(-100), isManager: true))
        XCTAssertNotNil(why, "سالب بلا وسم عكسي مرفوض")
        XCTAssertTrue((why ?? "").contains("سطر عكسي"))
    }

    /// العكسي مش على الإشارة بس: لازم يكون فيه تصحيح قبله بنفس المبلغ على نفس الشخص ونفس الشهر.
    /// من غير الشرط ده عكسي −١٠٠٠ على تصحيح +١٠٠ كان بيعدّي ويسيب الرصيد −٩٠٠ (ملاحظة المراجعة ١).
    func testAReversalWithNoCorrectionBeforeItIsRefused() throws {
        let why = refusal(MonthCorrection.written(try closed(),
                                                  draft: draft(-100, reason: "عكس", reversal: true),
                                                  isManager: true))
        XCTAssertNotNil(why, "مفيش تصحيح قبله، فمفيش حاجة تترجّع")
        XCTAssertTrue((why ?? "").contains("مفيش تصحيح"))
    }

    /// عكسي أكبر من التصحيح اللي بيرجّعه: مرفوض، والرصيد ما بينزلش تحت الصفر.
    func testAReversalBiggerThanTheCorrectionIsRefused() throws {
        let before = try closed()
        guard let one = written(MonthCorrection.written(before, draft: draft(100), isManager: true))
        else { return XCTFail("التصحيح ما اتكتبش") }
        let why = refusal(MonthCorrection.written(one.doc,
                                                  draft: draft(-1_000, reason: "عكس", reversal: true),
                                                  isManager: true))
        XCTAssertNotNil(why, "عكسي ١٠٠٠ على تصحيح ١٠٠ مرفوض")
        XCTAssertEqual(try standing(one.doc, "o1"), try standing(before, "o1") + 100, accuracy: 0.001,
                       "الرصيد زي ما هو بعد الرفض")
    }

    /// ونفس التصحيح ما بيترجّعش مرتين.
    func testTheSameCorrectionIsNotReversedTwice() throws {
        let before = try closed()
        guard let one = written(MonthCorrection.written(before, draft: draft(100), isManager: true)),
              let two = written(MonthCorrection.written(one.doc,
                                                        draft: draft(-100, reason: "عكس", reversal: true),
                                                        isManager: true))
        else { return XCTFail("العكسي الأول ما اتكتبش") }
        let why = refusal(MonthCorrection.written(two.doc,
                                                  draft: draft(-100, reason: "عكس تاني", reversal: true),
                                                  isManager: true))
        XCTAssertNotNil(why, "التصحيح اترجّع خلاص")
        XCTAssertTrue((why ?? "").contains("اترجّع"), "الجملة لازم تقول «اترجّع» زي ما الكود بيرجّعها")
        XCTAssertEqual(try standing(two.doc, "o1"), try standing(before, "o1"), accuracy: 0.001)
    }

    func testAReversalWithAPositiveAmountIsRefused() throws {
        let why = refusal(MonthCorrection.written(try closed(),
                                                  draft: draft(100, reversal: true), isManager: true))
        XCTAssertNotNil(why, "العكسي بيرجّع، فمبلغه بالسالب")
        XCTAssertTrue((why ?? "").contains("بالسالب"))
    }

    func testAPositiveCorrectionIsStillWritten() throws {
        let out = MonthCorrection.written(try closed(), draft: draft(100), isManager: true)
        XCTAssertNotNil(written(out))
    }

    /// التصحيح بيتكتب على شهر مقفول بس: الشهر المفتوح بيترفض بالاسم.
    func testTheOpenMonthIsNotCorrectedFromHere() throws {
        var d = draft(100)
        d.month = 4
        let out = MonthCorrection.written(try closed(), draft: d, isManager: true)
        XCTAssertNotNil(refusal(out))
        XCTAssertNil(written(out))
    }

    // MARK: - الصفوف القديمة

    /// الصف القديم اللي مالوش `why` ولا `per` لسه بيتقرا زي ما هو.
    func testOldDueRowsStillRead() throws {
        let d = try decode(try closed("""
        ,"odue":[{"o":"o1","a":40}]
        """))
        XCTAssertEqual(d.officerDues.count, 1)
        XCTAssertEqual(d.officerDues.first?.amount, 40)
        XCTAssertEqual(d.officerDues.first?.why, "")
        XCTAssertEqual(d.officerDues.first?.per, 0)
    }
}
