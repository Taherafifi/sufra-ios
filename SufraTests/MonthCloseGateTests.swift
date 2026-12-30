import XCTest
@testable import Sufra

/// الباب الأول — الدفعة التانية، النقطة ٢: فتح الشهر.
///
/// تلات حاجات: (١) عدّاد نشاط الفترة الجديدة بيفلتر الوجبات والتحصيلات والسدادات بالفترة واليوم
/// (F-BRK-29)، (٢) الفتح بعد نشاط ما بيمرّش غير بتحذير بيسمّي النشاط بالأعداد والمبالغ،
/// (٣) أي صف جديد مؤرخ في شهر مقفول بيترفض بالاسم قبل الدفع.
/// المرجع: ورقة `#exkzxk` بند ٣ (المعتمد `#rrftal`) وبريف `#ixen27`.
final class MonthCloseGateTests: XCTestCase {

    private func decode(_ raw: [String: Any]) throws -> BattalionData {
        let data = try JSONSerialization.data(withJSONObject: raw)
        return try JSONDecoder().decode(BattalionData.self, from: data)
    }

    private func raw(_ json: String) throws -> [String: Any] {
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8))
        return try XCTUnwrap(object as? [String: Any])
    }

    // MARK: - المدة الفعلية للفترة (المساعدات)

    /// مستند اتقفل فعلًا في يوم معيّن، واللي كان قبله. الفتح بيتوقف على نفس رفوضات الشهر،
    /// فالرفض بيطلع في رسالة التست بدل `nil` من غير سبب.
    private func closed(_ json: String, today: String) throws
        -> (folded: [String: Any], before: BattalionData) {
        let object = try raw(json)
        let before = try decode(object)
        let why = MonthCloseEngine.rawCloseProblem(object, doc: before, today: today) ?? ""
        let folded = try XCTUnwrap(MonthCloseEngine.fold(object, doc: before, today: today, label: "شهر 3"), why)
        return (folded, before)
    }

    private func monthRecord(_ folded: [String: Any]) throws -> [String: Any] {
        try XCTUnwrap((folded["months"] as? [[String: Any]])?.first, "السجل ما اتكتبش")
    }

    /// مستند فيه فترة جديدة بدأت ١ ديسمبر، والشهر اللي قبلها اتقفل.
    private func closedDoc(_ extra: String = "") throws -> [String: Any] {
        try raw("""
        {"per":4, "perStart":"2026-12-01", "locked":true,
         "closeUndo":{"st":"{}","per":3,"label":"شهر 3","at":1}
         \(extra)}
        """)
    }

    // MARK: - العدّاد (F-BRK-29)

    /// وجبة من يوم القفل (قبل بداية الفترة الجديدة) مابتتحسبش نشاط، واللي بعد البداية بتتحسب.
    func testAMealFromBeforeTheNewPeriodIsNotActivity() throws {
        let d = try decode(try closedDoc("""
        ,"meals":[{"id":"old","date":"2026-11-30","name":"قديمة","total":300,"p":3},
                  {"id":"new","date":"2026-12-02","name":"جديدة","total":200,"p":4}]
        """))
        let a = MonthCloseGate.activity(d)
        XCTAssertEqual(a.meals, 1, "وجبة يوم القفل ما بتتحسبش")
        XCTAssertEqual(a.mealTotal, 200, accuracy: 0.001)
    }

    /// سداد يوم القفل لوحده ما بيبررش قفل تاني: العدّاد بيطلع صفر.
    func testAPaymentOnTheLockDayIsNotActivity() throws {
        let d = try decode(try closedDoc("""
        ,"pays":[{"id":"p1","o":"o1","n":"محمود","a":100,"d":"2026-11-30"}]
        """))
        XCTAssertEqual(MonthCloseGate.activity(d).total, 0)
        XCTAssertNil(MonthCloseGate.reopenWarning(d), "مفيش نشاط يعني مفيش تحذير")
    }

    /// نفس النشاط بعد بداية الفترة بيتحسب، والسدادات كمان بتتفلتر.
    func testActivityAfterTheStartCounts() throws {
        let d = try decode(try closedDoc("""
        ,"pays":[{"id":"p1","o":"o1","n":"محمود","a":100,"d":"2026-12-05"}],
         "settle":[{"id":"s1","o":"o2","n":"سيد","net":50,"d":"2026-12-06","paid":true}]
        """))
        let a = MonthCloseGate.activity(d)
        XCTAssertEqual(a.pays, 1)
        XCTAssertEqual(a.settles, 1)
        XCTAssertEqual(a.payTotal, 100, accuracy: 0.001)
        XCTAssertEqual(a.settleTotal, 50, accuracy: 0.001)
    }

    // MARK: - التحذير المُسمّى

    /// التحذير بيسمّي النشاط بالأعداد والمبالغ قبل أي تغيير.
    func testTheWarningNamesTheActivityWithCountsAndAmounts() throws {
        let d = try decode(try closedDoc("""
        ,"meals":[{"id":"m1","date":"2026-12-02","name":"أ","total":200,"p":4},
                  {"id":"m2","date":"2026-12-03","name":"ب","total":200,"p":4}],
         "pays":[{"id":"p1","o":"o1","n":"محمود","a":100,"d":"2026-12-05"}]
        """))
        let warning = MonthCloseGate.reopenWarning(d)
        let text = try XCTUnwrap(warning)
        XCTAssertTrue(text.contains("وجبتين"), "العدد بالاسم: \(text)")
        XCTAssertTrue(text.contains(NumberText.plain(400)), "مجموع الوجبات: \(text)")
        XCTAssertTrue(text.contains("سداد واحد"), "السداد: \(text)")
        XCTAssertTrue(text.contains(NumberText.plain(100)), "مبلغ السداد: \(text)")
        XCTAssertTrue(text.contains("هيمسحه"), "التحذير بيقول إن الفتح هيمسح النشاط: \(text)")
    }

    /// فترة جديدة فاضية: مفيش تحذير، والفتح يمر عادي.
    func testAnEmptyNewPeriodHasNoWarning() throws {
        let d = try decode(try closedDoc())
        XCTAssertNil(MonthCloseGate.reopenWarning(d))
    }

    // MARK: - الشهر المقفول قراءة فقط

    /// أي صف جديد مؤرخ في الشهر المقفول بيترفض بالاسم قبل الدفع.
    func testANewRowDatedInTheClosedMonthIsRefused() throws {
        let before = try closedDoc()
        var after = before
        after["meals"] = [["id": "late", "date": "2026-11-20", "name": "متأخرة", "total": 100.0, "p": 3.0]]
        let problem = MonthCloseGate.closedMonthWriteProblem(before: before, after: after)
        let text = try XCTUnwrap(problem)
        XCTAssertTrue(text.contains("شهر 3"), "الرفض بيسمّي الشهر: \(text)")
        XCTAssertTrue(text.contains("قراءة فقط"))
    }

    /// سطر في الفترة المفتوحة بيعدّي عادي.
    func testARowInTheOpenPeriodPasses() throws {
        let before = try closedDoc()
        var after = before
        after["meals"] = [["id": "today", "date": "2026-12-10", "name": "النهاردة", "total": 200.0, "p": 4.0]]
        XCTAssertNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after))
    }

    /// الصفوف اللي كانت موجودة أصلًا مابتوقّفش الكتابة: البوابة بتحكم على الجديد بس.
    func testRowsThatWereAlreadyThereDoNotTripTheGate() throws {
        let before = try closedDoc("""
        ,"meals":[{"id":"old","date":"2026-11-20","name":"قديمة","total":100,"p":3}]
        """)
        var after = before
        after["meals"] = [["id": "old", "date": "2026-11-20", "name": "قديمة", "total": 100.0, "p": 3.0],
                          ["id": "today", "date": "2026-12-10", "name": "النهاردة", "total": 200.0, "p": 4.0]]
        XCTAssertNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after))
    }


    // MARK: - الثغرات الأربعة (#une6p3)

    /// تعديل صف **قائم** في الشهر المقفول بيترفض زي الجديد — البوابة بتحكم على التغيير مش على الإضافة.
    func testChangingAnExistingRowInTheClosedMonthIsRefused() throws {
        let before = try closedDoc("""
        ,"meals":[{"id":"old","date":"2026-11-20","name":"قديمة","total":100,"p":3}]
        """)
        var after = before
        after["meals"] = [["id": "old", "date": "2026-11-20", "name": "قديمة", "total": 900.0, "p": 3.0]]
        let problem = MonthCloseGate.closedMonthWriteProblem(before: before, after: after)
        XCTAssertNotNil(problem, "تعديل صف قائم في شهر مقفول لازم يترفض")
    }

    /// الكتابة اللي بتفك القفل (فتح الشهر) مابتتحكمش: هي اللي بترجّع صفوف الشهر.
    func testTheWriteThatUnlocksTheMonthIsNotBlocked() throws {
        let before = try closedDoc("""
        ,"meals":[{"id":"old","date":"2026-11-20","name":"قديمة","total":100,"p":3}]
        """)
        var after = before
        after.removeValue(forKey: "locked")
        after.removeValue(forKey: "closeUndo")
        XCTAssertNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after))
    }

    /// `perStart` فاضي: صف مؤرخ بيوم ومالوش فترة ماينفعش نثبت إنه مش من الشهر المقفول، فيترفض.
    func testADateOnlyRowIsRefusedWhenThePeriodStartIsMissing() throws {
        var before = try closedDoc()
        before.removeValue(forKey: "perStart")
        var after = before
        after["pays"] = [["id": "p1", "o": "o1", "n": "محمود", "a": 100.0, "d": "2026-11-05"]]
        XCTAssertNotNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after))
    }

    /// مصفوفة تانية مؤرخة (السدادات والتحصيلات) داخلة البوابة زي الوجبات.
    func testOtherDatedListsAreGuardedToo() throws {
        let before = try closedDoc()
        var after = before
        after["settle"] = [["id": "s1", "o": "o2", "n": "سيد", "net": 50.0, "d": "2026-11-10"]]
        XCTAssertNotNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after))
    }

    // MARK: - العيبين المسجّلين (#zxt1cx)

    /// الغلق نفسه ما بيترفضش: البوابة بتحكم على الكتابة **جوّه** شهر مقفول، مش على اللي بيقفله.
    /// الغلق هو اللي بيرحّل الشهر وبيكتب `arch` و`months` صفوف مؤرخة في الشهر المقفول بالأمر.
    func testTheCloseItselfIsNotRefused() throws {
        let before = try raw("""
        {"per":3, "perStart":"2026-11-01",
         "meals":[{"id":"m1","date":"2026-11-20","name":"قديمة","total":100,"p":3}],
         "deps":[{"who":"محمود","a":600,"d":"2026-11-02"}],
         "days":[{"d":"2026-11-20","note":"يوم"}]}
        """)
        var after = before
        after["locked"] = true
        after["per"] = 4.0
        after["perStart"] = "2026-12-01"
        after["closeUndo"] = ["st": "{}", "per": 3, "label": "شهر 3", "at": 1]
        after["months"] = [["per": 3.0, "label": "شهر 3", "approved": false]]
        after["arch"] = [["id": "m1", "date": "2026-11-20", "name": "قديمة", "total": 100.0, "p": 3.0]]
        after["meals"] = [[String: Any]]()
        after["odue"] = [[String: Any]]()
        after["deps"] = [["who": "محمود", "a": 600.0, "d": "2026-11-02", "folded": true]]
        XCTAssertNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after),
                     "الغلق بيرحّل الشهر ويكتب فيه بالأمر — مش كتابة جوّه شهر مقفول")
    }

    /// صفوف بلا `id` (`deps` و`days`) موجودة زي ما هي مابتوقّفش الدفع. المطابقة بالـ`id` لوحده
    /// كانت بتعدّها جديدة كل مرة، فكل كتابة بعد القفل كانت بتترفض — وزرار القفل كمان.
    func testIdlessRowsThatWereAlreadyThereDoNotTripTheGate() throws {
        let before = try closedDoc("""
        ,"deps":[{"who":"محمود","a":600,"d":"2026-11-02"}],
         "days":[{"d":"2026-11-20","note":"يوم"}]
        """)
        var after = before
        after["days"] = [["d": "2026-11-20", "note": "يوم"], ["d": "2026-12-10", "note": "يوم جديد"]]
        XCTAssertNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after),
                     "صف بلا id موجود زي ما هو مش تغيير")
    }

    /// الحذف ما بيفلتش: صف من الشهر المقفول اتشال من المستند بيترفض بالاسم.
    func testDeletingAClosedMonthRowIsRefused() throws {
        let before = try closedDoc("""
        ,"days":[{"d":"2026-11-20","note":"يوم"}]
        """)
        var after = before
        after["days"] = [[String: Any]]()
        let problem = MonthCloseGate.closedMonthWriteProblem(before: before, after: after)
        let text = try XCTUnwrap(problem, "حذف صف من شهر مقفول لازم يترفض")
        XCTAssertTrue(text.contains("اتشال"), text)
        XCTAssertTrue(text.contains("شهر 3"), "الرفض بيسمّي الشهر: \(text)")
    }

    /// سطر تصحيح الشهر المقفول هو الكتابة المسموحة الوحيدة جوّه الشهر — **وعكسي بس** (قرار طاهر،
    /// ٢٩ ديسمبر ٢٠٢٦): بيرجّع تصحيح موجود، والموجب مابقاش يعدّي.
    func testAReversalLineInTheClosedMonthPasses() throws {
        let before = try closedDoc("""
        ,"odue":[{"o":"o1","a":250,"why":"فاتورة كهربا","per":3,"corr":true}]
        """)
        var after = before
        after["odue"] = [["o": "o1", "a": 250.0, "why": "فاتورة كهربا", "per": 3.0,
                          MonthCorrection.markKey: true],
                         ["o": "o1", "a": -250.0, "why": "عكس فاتورة كهربا", "per": 3.0,
                          MonthCorrection.markKey: true]]
        XCTAssertNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after),
                     "العكسي على تصحيح موجود هو اللي بيعدّي")
    }

    /// `odue` و`offGone` كانوا برّه القايمة الثابتة (١١ اسم)، فكانت الكتابة فيهم بتعدّي — دلوقتي داخلة.
    func testAListOutsideTheOldElevenNamesIsGuardedToo() throws {
        let before = try closedDoc()
        var after = before
        after["offGone"] = [["dep": "سيد", "a": 300.0, "per": 3.0]]
        XCTAssertNotNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after),
                        "صف جديد في مصفوفة مش في القايمة القديمة لازم يترفض")
    }

    // MARK: - وسم التصحيح المستقل (نقطة لوحدها)

    /// (١) سطر تصحيح موسوم **موجب** في `odue` مابقاش بيعدّي: الشهر المقفول بيتصلح بالعكسي بس.
    func testAPositiveCorrectionLineIsRefusedByTheGate() throws {
        let before = try closedDoc()
        var after = before
        after["odue"] = [["o": "o1", "a": 250.0, "why": "فاتورة كهربا", "per": 3.0,
                          MonthCorrection.markKey: true]]
        let problem = MonthCloseGate.closedMonthWriteProblem(before: before, after: after)
        let text = try XCTUnwrap(problem, "التصحيح الموجب مابقاش يعدّي من البوابة")
        XCTAssertTrue(text.contains("سطر عكسي"), text)
    }

    /// وسبب مكتوب لوحده مش وسم: سطر فيه `why` بلا `corr` بيتعامل كتابة عادية وبيترفض.
    /// ده اللي بيثبت إن السطر بيعدّي بالحقل المستقل مش بالسبب.
    func testARowWithAReasonButNoMarkerIsRefused() throws {
        let before = try closedDoc()
        var after = before
        after["odue"] = [["o": "o1", "a": 250.0, "why": "فاتورة كهربا", "per": 3.0]]
        XCTAssertNotNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after),
                        "الوسم حقل مستقل، مش السبب")
    }

    /// (٢) وكتابة عادية على **نفس** المصفوفة (`odue` بلا سبب) بتترفض — الوسم هو الفرق، مش المصفوفة.
    func testAnOrdinaryWriteOnTheSameArrayIsRefused() throws {
        let before = try closedDoc()
        var after = before
        after["odue"] = [["o": "o1", "a": 250.0, "per": 3.0]]
        let problem = MonthCloseGate.closedMonthWriteProblem(before: before, after: after)
        let text = try XCTUnwrap(problem, "كتابة عادية في شهر مقفول لازم تترفض")
        XCTAssertTrue(text.contains("شهر 3"), text)
        XCTAssertTrue(text.contains("قراءة فقط"), text)
    }

    /// (٢) حذف سطر تصحيح ممنوع زي أي سطر تاني في الشهر المقفول: الغلط بيترجع بسطر عكسي مش بمسح.
    func testDeletingACorrectionLineIsRefused() throws {
        let before = try closedDoc("""
        ,"odue":[{"o":"o1","a":250,"why":"فاتورة كهربا","per":3,"corr":true}]
        """)
        var after = before
        after["odue"] = [[String: Any]]()
        let problem = MonthCloseGate.closedMonthWriteProblem(before: before, after: after)
        let text = try XCTUnwrap(problem, "حذف سطر التصحيح لازم يترفض")
        XCTAssertTrue(text.contains("اتشال"), text)
        XCTAssertTrue(text.contains("شهر 3"), text)
    }

    // MARK: - المدة الفعلية للفترة

    /// الفترة اللي بدأت ١ ديسمبر واتقفلت ٣٠ ديسمبر: السجل بيكتب بدايتها و**الفرق** بينها وبين يوم
    /// القفل — ٢٩ يوم — مش العدّ الشامل (٣٠) ومش عدد أيام الشهر.
    func testTheRecordKeepsTheStartAndTheActualLength() throws {
        let (folded, _) = try closed("""
        {"per":3, "perStart":"2026-12-01", "cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-14","name":"غدا","total":300,"eaters":["o1"]}]}
        """, today: "2026-12-30")
        let rec = try monthRecord(folded)
        XCTAssertEqual(rec["perStart"] as? String, "2026-12-01", "بداية الفترة على الصف نفسه")
        XCTAssertEqual(rec["daysElapsed"] as? Double ?? -1, 29, accuracy: 0.001, "المخزّن فرق مش عدّ شامل: ١ ديسمبر → ٣٠ ديسمبر = ٢٩")
    }

    /// فترة عدّت على آخر الشهر: ٢٠ ديسمبر ← ٥ يناير = **١٦** فرق مخزّن (والمعروض ١٧)، مش ٣١ ولا ١٢.
    func testAPeriodAcrossTheMonthEndCountsTheRealDays() throws {
        let (folded, _) = try closed("""
        {"per":3, "perStart":"2026-12-20", "cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-25","name":"غدا","total":300,"eaters":["o1"]}]}
        """, today: "2027-01-05")
        let rec = try monthRecord(folded)
        XCTAssertEqual(rec["daysElapsed"] as? Double ?? -1, 16, accuracy: 0.001, "١٢ يوم في ديسمبر و٤ كاملة في يناير قبل الخامس = ١٦")
    }

    /// القفل في يوم البداية نفسه: يوم واحد — مش صفر ومش يومين.
    func testClosingOnTheStartDayIsOneDay() throws {
        let (folded, before) = try closed("""
        {"per":3, "perStart":"2026-12-30", "cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-30","name":"غدا","total":300,"eaters":["o1"]}]}
        """, today: "2026-12-30")
        let rec = try monthRecord(folded)
        XCTAssertEqual(rec["daysElapsed"] as? Double ?? 1, 0, accuracy: 0.001, "قفل في يوم البداية = صفر فرق")
        let length = try XCTUnwrap(MonthCloseEngine.periodLength(before, today: "2026-12-30"))
        XCTAssertEqual(length.daysElapsed, 0)
        XCTAssertEqual(length.days, 1, "والعدّ الشامل يوم واحد")
        XCTAssertEqual(MonthCloseEngine.lengthText(length), "يوم واحد من " + HomeEngine.dayLabel("2026-12-30"))
    }

    /// مستند مكتوب فيه `perStart` فاضي: البداية بتتقرأ من أول يوم مؤرخ في المستند — نفس اليوم
    /// اللي بيفتح بيه الدفتر — والسجل بيكتب البداية اللي اتحسبت فعلاً.
    func testABookWithNoStartCountsFromItsFirstDatedMeal() throws {
        let (folded, _) = try closed("""
        {"per":3, "cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-08","name":"غدا","total":300,"eaters":["o1"]},
                  {"id":"m2","date":"2026-12-03","name":"فطار","total":100,"eaters":["o1"]}]}
        """, today: "2026-12-30")
        let rec = try monthRecord(folded)
        XCTAssertEqual(rec["perStart"] as? String, "2026-12-03", "أول يوم مؤرخ، مش أول صف في القايمة")
        XCTAssertEqual(rec["daysElapsed"] as? Double ?? -1, 27, accuracy: 0.001)
    }

    /// مستند مفيهوش لا بداية ولا يوم مؤرخ: السجل مابيكتبش مدة وهمية — المفتاحين مش موجودين،
    /// والصف نفسه مكتوب زي ما هو.
    func testABookWithNothingToCountWritesNoLength() throws {
        let (folded, before) = try closed("""
        {"per":3, "cash0":0, "officers":[{"id":"o1","name":"محمود"}]}
        """, today: "2026-12-30")
        XCTAssertNil(MonthCloseEngine.periodLength(before, today: "2026-12-30"))
        let rec = try monthRecord(folded)
        XCTAssertNil(rec["daysElapsed"], "مفيش صفر متخترع")
        XCTAssertNil(rec["perStart"])
        XCTAssertEqual(rec["label"] as? String, "شهر 3", "والصف نفسه اتكتب")
    }

    /// بداية بعد يوم القفل (تاريخ غلط في المستند) مابتطلعش مدة بالسالب: مفيش مفتاح ومفيش جملة.
    func testAStartAfterTheCloseDayGivesNoLength() throws {
        let (folded, before) = try closed("""
        {"per":3, "perStart":"2027-01-04", "cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2027-01-04","name":"غدا","total":300,"eaters":["o1"]}]}
        """, today: "2026-12-30")
        XCTAssertNil(MonthCloseEngine.periodLength(before, today: "2026-12-30"))
        let rec = try monthRecord(folded)
        XCTAssertNil(rec["daysElapsed"])
        XCTAssertNil(rec["perStart"])
    }

    /// المدة على الصف نفسه مش على نسخة الرجوع: لو النسخة اتفضّت (أو اتشالت) الصف لسه بيقول
    /// البداية وعدد الأيام.
    func testTheLengthDoesNotLiveInTheUndoCopy() throws {
        let pair = try closed("""
        {"per":3, "perStart":"2026-12-01", "cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-14","name":"غدا","total":300,"eaters":["o1"]}]}
        """, today: "2026-12-30")
        var folded = pair.folded
        XCTAssertNotNil(folded["closeUndo"], "النسخة بتتحفظ زي ما هي")
        folded.removeValue(forKey: "closeUndo")
        let rec = try monthRecord(folded)
        XCTAssertEqual(rec["perStart"] as? String, "2026-12-01")
        XCTAssertEqual(rec["daysElapsed"] as? Double ?? -1, 29, accuracy: 0.001)
    }

    /// الجملة اللي بتعرضها شاشة التقفيل: العدد بإعرابه الصح، والأرقام لاتينية.
    func testTheLengthSentenceAgreesWithTheDayCount() {
        let start = "2026-12-01"
        let from = " من " + HomeEngine.dayLabel(start)
        XCTAssertEqual(MonthCloseEngine.lengthText(.init(start: start, daysElapsed: 0)), "يوم واحد" + from)
        XCTAssertEqual(MonthCloseEngine.lengthText(.init(start: start, daysElapsed: 1)), "يومين" + from)
        XCTAssertEqual(MonthCloseEngine.lengthText(.init(start: start, daysElapsed: 4)), "5 أيام" + from)
        XCTAssertEqual(MonthCloseEngine.lengthText(.init(start: start, daysElapsed: 10)), "11 يوم" + from)
        XCTAssertEqual(MonthCloseEngine.lengthText(.init(start: start, daysElapsed: 29)), "30 يوم" + from)
    }

    /// الفرق المخزّن والعدّ المعروض حاجتين: الصف بيقول ٢٩، والشاشة بتقول «٣٠ يوم» — نفس الفترة.
    func testTheStoredElapsedIsNotTheDisplayedCount() throws {
        let (folded, _) = try closed("""
        {"per":3, "perStart":"2026-12-01", "cash0":0,
         "officers":[{"id":"o1","name":"محمود"}],
         "meals":[{"id":"m1","date":"2026-12-14","name":"غدا","total":300,"eaters":["o1"]}]}
        """, today: "2026-12-30")
        let rec = try monthRecord(folded)
        XCTAssertEqual(rec["daysElapsed"] as? Double ?? -1, 29, accuracy: 0.001, "المخزّن: فرق")
        XCTAssertNil(rec["days"], "والعدّ الشامل مش مخزّن معاه")
        let length = try XCTUnwrap(MonthCloseEngine.monthLength(rec), "القارئ بيقرا الصف نفسه")
        XCTAssertEqual(length.daysElapsed, 29)
        XCTAssertEqual(length.days, 30, "والمعروض ٣٠")
        XCTAssertTrue(MonthCloseEngine.lengthText(length).hasPrefix("30 يوم"), MonthCloseEngine.lengthText(length))
    }

    /// الأرشيف بيقرا الحقلين من صف الشهر: الصف اللي فيهم بيرجّع مدة، والصف القديم اللي اتقفل قبل
    /// ما يتكتبوا بيرجّع nil («مش مسجّلة») مش صفر.
    func testTheArchiveReadsTheLengthFromTheMonthRow() throws {
        XCTAssertNil(MonthCloseEngine.monthLength(["per": 3.0, "label": "شهر 3"]), "صف قديم: مفيش مدة")
        XCTAssertNil(MonthCloseEngine.monthLength(["per": 3.0, "perStart": "2026-12-01"]), "بداية بلا فرق: مفيش مدة")
        XCTAssertNil(MonthCloseEngine.monthLength(["per": 3.0, "daysElapsed": 29.0]), "فرق بلا بداية: مفيش مدة")
        XCTAssertNil(MonthCloseEngine.monthLength(["per": 3.0, "perStart": "مش تاريخ", "daysElapsed": 29.0]))
        let length = try XCTUnwrap(MonthCloseEngine.monthLength(["per": 3.0, "perStart": "2026-12-01",
                                                                 "daysElapsed": 29.0]))
        XCTAssertEqual(length.start, "2026-12-01")
        XCTAssertEqual(length.daysElapsed, 29)
        XCTAssertEqual(length.days, 30)
        XCTAssertEqual(MonthCloseEngine.monthLength(["per": 3.0, "perStart": "2026-12-01",
                                                     "daysElapsed": 0.0])?.days, 1, "يوم واحد مش صفر")
    }

    /// مستند مفتوح (مفيش قفل) البوابة مابتلمسوش.
    func testAnOpenDocumentIsNeverBlocked() throws {
        let before = try raw("""
        {"per":4, "perStart":"2026-12-01", "meals":[]}
        """)
        var after = before
        after["meals"] = [["id": "m1", "date": "2026-11-20", "name": "قديمة", "total": 100.0, "p": 3.0]]
        XCTAssertNil(MonthCloseGate.closedMonthWriteProblem(before: before, after: after))
    }
}
