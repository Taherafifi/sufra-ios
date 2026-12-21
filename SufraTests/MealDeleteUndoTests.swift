import XCTest
@testable import Sufra

/// بند ٢٥٨: حذف الوجبة كان بيمسح من غير أي أثر — لا سطر في السلة ولا نسخة على ستاك «تراجع»،
/// فكارت التراجع ماكانش بيظهر والوجبة كانت بتختفي للأبد.
///
/// التستات دي بتدوس على المسار الحقيقي (`deleteMeal` / `undoLast`) على مستند ديمو محمّل فعلًا،
/// والكتابة في الديمو بتقع في المستند نفسه.
@MainActor
final class MealDeleteUndoTests: XCTestCase {

    private func loaded() -> AppModel {
        let m = AppModel()
        m.enterDemo(role: "owner")
        return m
    }

    /// الوجبة زي ما هي في المستند، لل مقارنة بالحرف.
    private func rawMeal(_ m: AppModel, id: String) -> [String: Any]? {
        guard let rows = m.rawDoc["meals"] as? [[String: Any]] else { return nil }
        return rows.first { ($0["id"] as? String) == id }
    }

    // MARK: (أ) الحذف بيسجّل سطر سلة

    func testDeletingAMealWritesATrashRow() async throws {
        let m = loaded()
        let meal = try XCTUnwrap(m.doc.meals.first)
        let before = m.rows("trash").count

        await m.deleteMeal(meal)

        let trash = m.rows("trash")
        XCTAssertEqual(trash.count, before + 1, "الحذف ماكتبش سطر في السلة")
        let row = try XCTUnwrap(trash.last)
        XCTAssertEqual(row["kind"] as? String, "meal")
        let kept = try XCTUnwrap(row["row"] as? [String: Any])
        XCTAssertEqual(kept["id"] as? String, meal.id, "السطر المحفوظ مش هو الوجبة اللي اتمسحت")
        XCTAssertTrue((row["label"] as? String ?? "").contains(meal.name))
        XCTAssertNil(rawMeal(m, id: meal.id), "الوجبة لسه في المستند بعد الحذف")
    }

    // MARK: (ب) الكارت بيظهر

    func testTheUndoCardAppearsAfterDeletingAMeal() async throws {
        let m = loaded()
        XCTAssertFalse(m.canUndo, "الديمو بيبدأ بستاك تراجع فاضي")
        let meal = try XCTUnwrap(m.doc.meals.first)

        await m.deleteMeal(meal)

        XCTAssertTrue(m.canUndo, "بعد الحذف مفيش عملية تتراجع — الكارت مش هيظهر")
        XCTAssertTrue(m.lastUndoLabel.contains(meal.name),
                      "عنوان التراجع مش بيقول أنهي وجبة: \(m.lastUndoLabel)")
    }

    // MARK: (ج) التراجع بيرجّع الوجبة بكل حقولها

    func testUndoBringsTheMealBackWithEveryField() async throws {
        let m = loaded()
        let meal = try XCTUnwrap(m.doc.meals.first)
        let before = try XCTUnwrap(rawMeal(m, id: meal.id))
        // الحقول اللي بتبان في الشاشات واللي بتتحسب: الأكلين، الكميات، والغاز
        let eatersBefore = meal.eaters
        let ingsBefore = meal.ings.map { ($0.n, $0.use ?? 0) }
        let totalBefore = meal.total

        await m.deleteMeal(meal)
        await m.undoLast()

        let after = try XCTUnwrap(rawMeal(m, id: meal.id), "التراجع مارجّعش الوجبة")
        XCTAssertEqual(after["eaters"] as? [String], eatersBefore, "الأكلين اختلفوا بعد التراجع")
        XCTAssertEqual(after["total"] as? Double, totalBefore, "الإجمالي اختلف بعد التراجع")
        let ingsAfter = (m.doc.meals.first { $0.id == meal.id }?.ings ?? []).map { ($0.n, $0.use ?? 0) }
        XCTAssertEqual(ingsAfter.map { $0.0 }, ingsBefore.map { $0.0 }, "المكوّنات اختلفت")
        XCTAssertEqual(ingsAfter.map { $0.1 }, ingsBefore.map { $0.1 }, "كميات المكوّنات اختلفت")
        // السطر بالحرف، مش الحقول اللي فحصناها بس
        XCTAssertEqual(NSDictionary(dictionary: after), NSDictionary(dictionary: before),
                       "الصف الراجع مش هو الصف اللي كان")
    }

    /// وجبة عليها غاز: الحذف بيرجّع الغاز للأنبوبة، والتراجع بيرجّع الوجبة **والغاز** مع بعض.
    func testUndoAlsoBringsBackTheGasTheMealCarried() async throws {
        let m = loaded()
        // وجبة عليها غاز على الأنبوبة المفتوحة في الديمو
        var raw = m.rawDoc
        var meals = (raw["meals"] as? [[String: Any]]) ?? []
        guard !meals.isEmpty else { XCTFail("الديمو مفيش فيه وجبات"); return }
        meals[0]["gasCents"] = 9000
        meals[0]["gasCylinder"] = "c1"
        raw["meals"] = meals
        // الأنبوبة في الديمو بتبدأ مليانة (remainingCents = costCents = 9000)، والغاز الراجع
        // بيتحسب بـ`min(cost, held + cents)` فمفيش فرق يبان. بننزّلها لـ1000 عشان الرجوع يبان.
        guard var cylinders = raw["gasCylinders"] as? [[String: Any]] else {
            XCTFail("الديمو مفيش فيه أنابيب غاز")
            return
        }
        guard let ci = cylinders.firstIndex(where: { ($0["id"] as? String) == "c1" }) else {
            XCTFail("الأنبوبة c1 مش في الديمو")
            return
        }
        cylinders[ci]["remainingCents"] = 1000
        cylinders[ci]["percent"] = 11
        raw["gasCylinders"] = cylinders
        m.applyDemo(raw)
        let meal = try XCTUnwrap(m.doc.meals.first { !$0.gasCylinder.isEmpty })
        XCTAssertEqual(meal.gasCents ?? 0, 9000)

        func remaining() -> Double {
            m.doc.gasCylinders.first { $0.id == "c1" }?.remainingCents ?? -1
        }
        let remainingBefore = remaining()

        await m.deleteMeal(meal)
        XCTAssertGreaterThan(remaining(), remainingBefore, "الغاز مارجعش للأنبوبة وقت الحذف")

        await m.undoLast()
        XCTAssertEqual(remaining(), remainingBefore, accuracy: 0.005,
                       "التراجع مارجّعش الأنبوبة لحالتها")
        let back = try XCTUnwrap(rawMeal(m, id: meal.id))
        XCTAssertEqual(back["gasCents"] as? Int, 9000, "الوجبة رجعت من غير غازها")
    }
}
