import XCTest
@testable import Sufra

/// الباب الأول — الدفعة التانية، النقطة ١: التراجع الجراحي (حذف الوجبة).
///
/// الشغل كله في `TrashRestore`: صف السلة بيستهلك مرة واحدة، الوجبة بترجع بسطرها وفلوسها، الغاز
/// بيرجع معاها من نفس الأنبوبة، ووجبة الشهر المقفول بتترفض بالاسم قبل أي كتابة.
/// المرجع: ورقة `#exkzxk` بند ٢، وبريف `#jk2o6g`.
final class TrashRestoreTests: XCTestCase {

    private let now: Double = 1_800_000_000_000
    private let day: Double = 24 * 3600 * 1000

    private func mealRow(id: String, name: String = "وجبة", per: Double = 4,
                         gasCents: Double = 0, cylinder: String = "") -> [String: Any] {
        var row: [String: Any] = ["id": id, "date": "2026-12-20", "t": "l", "name": name,
                                  "total": 200.0, "sub": false, "eaters": ["o1"], "p": per]
        if gasCents > 0 {
            row["gasCents"] = gasCents
            row["gasCylinder"] = cylinder
        }
        return row
    }

    private func binRow(_ row: [String: Any], kind: String = "meal",
                        at: Double, id: String = "t1") -> [String: Any] {
        ["id": id, "kind": kind, "label": (row["name"] as? String) ?? "سطر", "at": at, "row": row]
    }

    private func doc(meals: [[String: Any]] = [], trash: [[String: Any]] = [],
                     per: Double = 4, cylinders: [[String: Any]] = [],
                     locked: Bool = false, months: [[String: Any]] = []) -> [String: Any] {
        var d: [String: Any] = ["per": per, "meals": meals, "trash": trash]
        if !cylinders.isEmpty { d["gasCylinders"] = cylinders }
        if locked { d["locked"] = true }
        if !months.isEmpty { d["months"] = months }
        return d
    }

    private func restored(_ outcome: TrashRestore.Outcome) -> (doc: [String: Any], log: String)? {
        if case .restored(let doc, let log) = outcome { return (doc, log) }
        return nil
    }

    private func refusal(_ outcome: TrashRestore.Outcome) -> String? {
        if case .refused(let why) = outcome { return why }
        return nil
    }

    private func mealIDs(_ doc: [String: Any]) -> [String] {
        ((doc["meals"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
    }

    private func binIDs(_ doc: [String: Any]) -> [String] {
        ((doc["trash"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
    }

    // MARK: - الوجبة بترجع بسطرها

    /// الوجبة بترجع لمكانها بكل حقولها، وصف السلة بيتشال في نفس الكتابة.
    func testAMealComesBackWithItsOwnRowAndTheBinRowIsConsumed() {
        let row = mealRow(id: "m1", name: "كبسة")
        let out = TrashRestore.restore(doc(trash: [binRow(row, at: now - day)]), key: "t1")
        guard let result = restored(out) else { return XCTFail("الوجبة ما رجعتش") }
        XCTAssertEqual(mealIDs(result.doc), ["m1"])
        XCTAssertTrue(binIDs(result.doc).isEmpty, "صف السلة بيستهلك مرة واحدة")
        let back = ((result.doc["meals"] as? [[String: Any]]) ?? []).first ?? [:]
        XCTAssertEqual(back["name"] as? String, "كبسة")
        XCTAssertEqual(back["total"] as? Double, 200)
        XCTAssertEqual(back["p"] as? Double, 4)
        XCTAssertEqual(back["eaters"] as? [String], ["o1"])
        XCTAssertEqual(result.log, "استرجاع وجبة كبسة من السلة")
    }

    /// الاسترجاع التاني على نفس الصف بيترفض بالاسم: لا وجبة مكررة ولا سحب مزدوج (TRASH-25).
    func testTheSecondRestoreOfTheSameRowIsRefusedByName() {
        let row = mealRow(id: "m1")
        let first = TrashRestore.restore(doc(trash: [binRow(row, at: now - day)]), key: "t1")
        guard let once = restored(first) else { return XCTFail("الأول ما رجعتش") }
        let second = TrashRestore.restore(once.doc, key: "t1")
        XCTAssertNotNil(refusal(second), "التاني لازم يترفض بالاسم")
        XCTAssertNil(restored(second))
        XCTAssertEqual(mealIDs(once.doc), ["m1"], "مافيش وجبة تانية اتضافت")
    }

    /// صف مش في السلة خلاص (اتسحب أو اتمسح) بيترفض بالاسم، والمستند ما بيتغيّرش.
    func testARowThatIsNoLongerInTheBinIsRefusedByName() {
        let d = doc()
        let out = TrashRestore.restore(d, key: "t9")
        let why = refusal(out)
        XCTAssertNotNil(why)
        XCTAssertTrue((why ?? "").contains("مش في السلة"))
        XCTAssertTrue(mealIDs(d).isEmpty)
    }

    /// صف مش مقروء في السلة بيوقف الاسترجاع كله: مفيش كتابة نصّية.
    func testUnreadableRowsStopTheRestore() {
        var d = doc(trash: [binRow(mealRow(id: "m1"), at: now - day)])
        d["trash"] = [["id": "t1", "kind": "meal"], "سطر مش مقروء"]
        if case .unreadable = TrashRestore.restore(d, key: "t1") {} else {
            XCTFail("قايمة فيها سطر مش مقروء لازم توقف الاسترجاع")
        }
    }

    /// صف مالوش نسخة محفوظة بيترفض بالاسم، مش بيرجع سطر فاضي.
    func testAMealWithNoPayloadIsRefusedByName() {
        let d: [String: Any] = ["per": 4.0, "meals": [[String: Any]](),
                                "trash": [["id": "t1", "kind": "meal", "label": "وجبة"]]]
        let out = TrashRestore.restore(d, key: "t1")
        XCTAssertNotNil(refusal(out))
        XCTAssertNil(restored(out))
    }

    // MARK: - الغاز يرجع مع الوجبة

    /// وجبة الغاز بترجع بسطرها وتحميلها: نفس الأنبوبة بتنزل بقيمة الغاز اللي كانت شايلاه
    /// (TRASH-12 · TRASH-24). الرفض القديم اللي كان بيقول «رجّعها من تراجع» اتشال.
    func testAGasMealComesBackWithItsGasTakenFromTheSameCylinder() {
        let cylinder: [String: Any] = ["id": "cyl1", "remainingCents": 1_000.0, "costCents": 5_000.0]
        let row = mealRow(id: "m1", name: "كبسة", gasCents: 500, cylinder: "cyl1")
        let out = TrashRestore.restore(doc(trash: [binRow(row, at: now - day)], cylinders: [cylinder]),
                                       key: "t1")
        guard let result = restored(out) else { return XCTFail("وجبة الغاز ما رجعتش") }
        let back = ((result.doc["meals"] as? [[String: Any]]) ?? []).first ?? [:]
        XCTAssertEqual(back["gasCents"] as? Double, 500, "التحميل رجع مع السطر")
        XCTAssertEqual(back["gasCylinder"] as? String, "cyl1")
        let cyl = ((result.doc["gasCylinders"] as? [[String: Any]]) ?? []).first ?? [:]
        XCTAssertEqual(cyl["remainingCents"] as? Double, 500, "الغاز اتاخد من نفس الأنبوبة")
        XCTAssertTrue(result.log.contains("غاز"), "السجل بيسمّي الغاز: \(result.log)")
    }

    /// وجبة بلا غاز مابتلمسش أي أنبوبة.
    func testAMealWithNoGasLeavesTheCylindersAlone() {
        let cylinder: [String: Any] = ["id": "cyl1", "remainingCents": 1_000.0, "costCents": 5_000.0]
        let out = TrashRestore.restore(doc(trash: [binRow(mealRow(id: "m1"), at: now - day)],
                                          cylinders: [cylinder]), key: "t1")
        guard let result = restored(out) else { return XCTFail("ما رجعتش") }
        let cyl = ((result.doc["gasCylinders"] as? [[String: Any]]) ?? []).first ?? [:]
        XCTAssertEqual(cyl["remainingCents"] as? Double, 1_000)
    }

    // MARK: - قفل الشهر

    /// وجبة من شهر مقفول بتترفض بالاسم قبل أي كتابة، والسلة ما بتتلمسش (TRASH-03).
    func testAMealFromAClosedMonthIsRefusedBeforeAnyWrite() {
        let row = mealRow(id: "m1", per: 3)
        let d = doc(trash: [binRow(row, at: now - day)], per: 5, locked: true)
        let out = TrashRestore.restore(d, key: "t1")
        let why = refusal(out)
        XCTAssertNotNil(why)
        XCTAssertTrue((why ?? "").contains("شهر مقفول"), "الرفض بيسمّي السبب: \(why ?? "")")
        XCTAssertTrue((why ?? "").contains("افتح الشهر الأول"))
        XCTAssertTrue(binIDs(d) == ["t1"], "الصف فضل في السلة")
    }

    /// القفل والاعتماد ما بيتغيّروش من باب السلة: وجبة من الفترة المفتوحة بترجع والقفل ثابت
    /// وسجل الاعتماد زي ما هو (TRASH-19).
    func testTheLockAndTheApprovalAreUntouchedByARestore() {
        let months: [[String: Any]] = [["per": 4.0, "approved": true]]
        let row = mealRow(id: "m1", per: 5)
        let d = doc(trash: [binRow(row, at: now - day)], per: 5, locked: true, months: months)
        let out = TrashRestore.restore(d, key: "t1")
        guard let result = restored(out) else { return XCTFail("وجبة الفترة المفتوحة لازم ترجع") }
        XCTAssertEqual(result.doc["locked"] as? Bool, true, "القفل ثابت")
        let after = ((result.doc["months"] as? [[String: Any]]) ?? []).first ?? [:]
        XCTAssertEqual(after["approved"] as? Bool, true, "الاعتماد ثابت")
    }

    // MARK: - السلة هي الآلية

    /// ست وجبات محذوفة كلها بترجع من السلة — مش من مكدس الخمسة (TRASH-14).
    func testSixDeletedMealsAreAllRestorableFromTheBin() {
        let rows = (0..<6).map { binRow(mealRow(id: "m\($0)", name: "وجبة \($0)"),
                                        at: now - Double($0) * day, id: "t\($0)") }
        var current = doc(trash: rows)
        for i in 0..<6 {
            guard let result = restored(TrashRestore.restore(current, key: "t\(i)")) else {
                return XCTFail("الوجبة \(i) ما رجعتش")
            }
            current = result.doc
        }
        XCTAssertEqual(mealIDs(current).count, 6)
        XCTAssertTrue(binIDs(current).isEmpty)
    }

    // MARK: - النوع الغريب والمصروف

    /// استرجاع مصروف بيرجّعه لجدوله، وصف الجار في السلة بيفضل مكانه (المخالفة #xspykq).
    func testASpendComesBackAndTheNeighbourRowStaysInTheBin() {
        let spend: [String: Any] = ["id": "sp1", "who": "مورد الأرز", "a": 200.0,
                                    "d": "2026-12-15", "p": 3.0]
        let neighbour = binRow(mealRow(id: "m1"), at: now - day, id: "t2")
        let entry: [String: Any] = ["id": "t1", "kind": "spend", "label": "مصروف تجريبي",
                                    "at": now - day, "row": spend]
        var d = doc(trash: [entry, neighbour])
        d["sp"] = [[String: Any]]()

        let out = TrashRestore.restore(d, key: "t1")
        guard let result = restored(out) else { return XCTFail("المصروف ما رجعش") }
        let back = ((result.doc["sp"] as? [[String: Any]]) ?? []).first ?? [:]
        XCTAssertEqual(back["id"] as? String, "sp1")
        XCTAssertEqual(back["who"] as? String, "مورد الأرز")
        XCTAssertEqual(binIDs(result.doc), ["t2"], "صف الجار فضل في السلة")
    }

    /// النوع الغريب بيترفض بالاسم: الصف بيفضل في السلة، الجدول ما بيتغيّرش، والسجل ما يتكتبش
    /// فيه سطر «استرجاع» على حاجة ما رجعتش.
    func testAnUnknownKindIsRefusedAndNothingMoves() {
        let spend: [String: Any] = ["id": "spdemo1", "who": "مورد الأرز", "a": 200.0]
        let entry: [String: Any] = ["id": "trashdemo1", "kind": "sp", "label": "مصروف تجريبي",
                                    "at": now - day, "row": spend]
        var d = doc(trash: [entry])
        d["sp"] = [[String: Any]]()
        d["log"] = [["a": "سطر قبل", "t": now]]

        let out = TrashRestore.restore(d, key: "trashdemo1")
        let why = refusal(out)
        XCTAssertNotNil(why, "النوع الغريب لازم يترفض بالاسم")
        XCTAssertTrue((why ?? "").contains("sp"), "الرفض بيسمّي النوع: \(why ?? "")")
        XCTAssertNil(restored(out))
        XCTAssertEqual(binIDs(d), ["trashdemo1"], "الصف فضل مكانه")
        XCTAssertEqual((d["sp"] as? [[String: Any]])?.count, 0, "الجدول ما اتغيّرش")
        XCTAssertEqual((d["log"] as? [[String: Any]])?.count, 1, "السجل ما اتغيّرش")
    }

    // MARK: - المشتريات

    /// الشراء بيرجع بصوره من السلة، وصف السلة بيستهلك (TRASH-08 · TRASH-13).
    func testAPurchaseComesBackWithItsPhotosAndTheBinRowIsConsumed() {
        let buy: [String: Any] = ["id": "b1", "item": "أرز", "total": 800, "p": 4.0,
                                  "cu": "محمود", "ph": ["ph1", "ph2"]]
        var tombstone = buy
        tombstone["del"] = now - day
        let entry = PurchaseTrash.entry(buy, at: now - day, id: "t1")
        let d = doc(trash: [entry])
        var withTombstone = d
        withTombstone["buys"] = [DocPrune.tombstone(tombstone)]

        let out = TrashRestore.restore(withTombstone, key: "t1")
        guard let result = restored(out) else { return XCTFail("الشراء ما رجعش") }
        let back = ((result.doc["buys"] as? [[String: Any]]) ?? []).first ?? [:]
        XCTAssertEqual(back["item"] as? String, "أرز", "الاسم رجع")
        XCTAssertEqual(back["ph"] as? [String], ["ph1", "ph2"], "الصور رجعت معاه")
        XCTAssertNil(back["del"], "رجع حي")
        XCTAssertTrue(binIDs(result.doc).isEmpty)
    }

    // MARK: - صرف المراقبة (بند ٧٣ب)

    /// الصرف اللي اتحذف من المراقبة بيرجع بنفس السطر، وصف السلة بيستهلك مرة واحدة.
    func testAnIssueComesBackWithItsOwnRowAndTheBinRowIsConsumed() {
        let row: [String: Any] = ["id": "i1", "k": "f", "item": "رز", "unit": "كيس",
                                 "qty": 2.0, "d": "2026-12-20", "p": 4.0]
        var d = doc(trash: [binRow(row, kind: "issue", at: now - day)])
        d["iss"] = [[String: Any]]()

        let out = TrashRestore.restore(d, key: "t1")
        guard let result = restored(out) else { return XCTFail("الصرف ما رجعش") }
        let iss = (result.doc["iss"] as? [[String: Any]]) ?? []
        XCTAssertEqual(iss.compactMap { $0["id"] as? String }, ["i1"])
        XCTAssertEqual(iss.first?["item"] as? String, "رز")
        XCTAssertEqual(iss.first?["qty"] as? Double, 2)
        XCTAssertTrue(binIDs(result.doc).isEmpty, "صف السلة بيستهلك مرة واحدة")
    }

    /// الصف الموجود خلاص ما بيترجعش تاني، والسلة ما بتتمسحش عشان المحاولة.
    func testAnIssueAlreadyInTheListIsRefusedAndTheBinRowStays() {
        let row: [String: Any] = ["id": "i1", "item": "رز"]
        var d = doc(trash: [binRow(row, kind: "issue", at: now - day)])
        d["iss"] = [row]

        let out = TrashRestore.restore(d, key: "t1")
        XCTAssertNotNil(refusal(out), "الصف كان المفروض يترفض")
        XCTAssertEqual(binIDs(d), ["t1"], "السلة ما بتتمسحش مع الرفض")
    }

    /// استرجاع صف ما بيمسحش غيره: السلة بتفقد السطر اللي رجع بس (بند ٨ — الاسترجاع مش مسح نهائي).
    func testRestoringOneRowLeavesTheOtherBinRowsAlone() {
        let meal = mealRow(id: "m1")
        let spend: [String: Any] = ["id": "s1", "who": "مورد الأرز", "a": 200.0, "d": "2026-12-15"]
        let d = doc(trash: [binRow(meal, at: now - day, id: "t1"),
                            binRow(spend, kind: "spend", at: now - 2 * day, id: "t2")])

        let out = TrashRestore.restore(d, key: "t1")
        guard let result = restored(out) else { return XCTFail("الوجبة ما رجعتش") }
        XCTAssertEqual(binIDs(result.doc), ["t2"], "السطر التاني اتمسح مع الاسترجاع")
        let spends = (result.doc["sp"] as? [[String: Any]]) ?? []
        XCTAssertTrue(spends.isEmpty, "المصروف اترجع من غير ما يطلب")
    }

    /// صف سلة بلا نسخة محفوظة بيرفض بالاسم.
    func testAnIssueBinRowWithNoPayloadIsRefusedByName() {
        let d: [String: Any] = ["trash": [["id": "t1", "kind": "issue", "at": now - day]]]
        let out = TrashRestore.restore(d, key: "t1")
        let why = refusal(out)
        XCTAssertNotNil(why, "السطر بلا نسخة كان المفروض يترفض")
        XCTAssertTrue((why ?? "").contains("السلة"), "الجملة: \(why ?? "")")
    }
}
