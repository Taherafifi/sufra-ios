import XCTest
@testable import Sufra

/// بند ٢٥٩: تعديل الوجبة كان بيعدّي من غير بوابة الفترة، فتعديل يودّي الوجبة لشهر مقفول كان
/// بيتكتب، ومعاه تاريخ مشوّه وتكلفة صفر.
///
/// الإصلاح إن التعديل بينادي **نفس** `MealWriter.problem` اللي الإضافة بتناديها. التستات دي
/// بتثبت الحكم، وبتثبت كمان إن الرفض **مابيكتبش**: بصمة المستند قبل وبعد لازم تكون واحدة.
@MainActor
final class MealEditGateTests: XCTestCase {

    private func loaded() -> AppModel {
        let m = AppModel()
        m.enterDemo(role: "owner")
        return m
    }

    /// بصمة المستند: كل المفاتيح مرتبة، فمقارنة نصين بتقول إن حاجة اتكتبت ولا لأ — مش الرسالة بس.
    private func fingerprint(_ m: AppModel) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: m.rawDoc,
                                                     options: [.sortedKeys]) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func firstMeal(_ m: AppModel) throws -> Meal {
        try XCTUnwrap(m.doc.meals.first, "الديمو مفيش فيه وجبات")
    }

    /// تعديل يودّي الوجبة لشهر مقفول: مرفوض، ومفيش كتابة.
    func testEditingIntoAClosedMonthIsRefusedAndWritesNothing() async throws {
        let m = loaded()
        let meal = try firstMeal(m)
        var draft = MealDraft(meal: meal)
        let closedDay = "2026-11-30"   // قبل perStart (2026-12-01)
        draft.date = closedDay
        let expected = try XCTUnwrap(MealWriter.problem(draft, periodStart: m.doc.perStart),
                                     "البوابة نفسها لازم ترفض اليوم ده")
        let before = fingerprint(m)

        let ok = await m.updateMeal(meal, draft: draft)

        XCTAssertFalse(ok, "التعديل لشهر مقفول عدّى")
        XCTAssertEqual(m.error, expected, "الرسالة لازم تكون رسالة البوابة نفسها")
        XCTAssertEqual(fingerprint(m), before, "الرفض كتب في المستند")
        XCTAssertEqual(m.doc.meals.first { $0.id == meal.id }?.date, meal.date,
                       "تاريخ الوجبة اتغيّر")
    }

    /// تاريخ مشوّه: مرفوض، ومفيش كتابة.
    func testEditingToAMalformedDateIsRefusedAndWritesNothing() async throws {
        let m = loaded()
        let meal = try firstMeal(m)
        var draft = MealDraft(meal: meal)
        draft.date = "2026-13-45"
        let expected = try XCTUnwrap(MealWriter.problem(draft, periodStart: m.doc.perStart))
        let before = fingerprint(m)

        let ok = await m.updateMeal(meal, draft: draft)

        XCTAssertFalse(ok, "تاريخ مشوّه عدّى في التعديل")
        XCTAssertEqual(m.error, expected)
        XCTAssertEqual(fingerprint(m), before, "الرفض كتب في المستند")
    }

    /// تكلفة صفر: نفس حكم الإضافة بالحرف — مش حكم تاني.
    func testEditingToAZeroCostGetsTheSameRulingAsAdding() async throws {
        let m = loaded()
        let meal = try firstMeal(m)
        var draft = MealDraft(meal: meal)
        for i in draft.lines.indices {
            draft.lines[i].q = "0"
            draft.lines[i].p = "0"
        }
        draft.flatTotal = "0"
        let expected = try XCTUnwrap(MealWriter.problem(draft, periodStart: m.doc.perStart),
                                     "البوابة لازم ترفض التكلفة صفر")
        let before = fingerprint(m)

        let ok = await m.updateMeal(meal, draft: draft)
        let editError = m.error

        XCTAssertFalse(ok, "تكلفة صفر عدّت في التعديل")
        XCTAssertEqual(editError, expected)
        XCTAssertEqual(fingerprint(m), before, "الرفض كتب في المستند")

        // ونفس الحكم من باب الإضافة: نفس الـdraft، نفس الجملة
        let added = await m.saveMeal(draft)
        XCTAssertFalse(added, "تكلفة صفر عدّت في الإضافة")
        XCTAssertEqual(m.error, editError, "الإضافة والتعديل اختلفوا في الحكم")
    }

    /// تعديل سليم في الشهر المفتوح: بيعدي وبيتكتب.
    func testAValidEditInTheOpenMonthIsWritten() async throws {
        let m = loaded()
        let meal = try firstMeal(m)
        var draft = MealDraft(meal: meal)
        draft.name = meal.name + " معدّلة"
        XCTAssertNil(MealWriter.problem(draft, periodStart: m.doc.perStart),
                     "الـdraft السليم مايترفضش")
        let before = fingerprint(m)

        let ok = await m.updateMeal(meal, draft: draft)

        XCTAssertTrue(ok, "تعديل سليم اترفض: \(m.error)")
        XCTAssertNotEqual(fingerprint(m), before, "التعديل مارجعش بكتابة")
        XCTAssertEqual(m.doc.meals.first { $0.id == meal.id }?.name, draft.name,
                       "الاسم ما اتكتبش في الوجبة")
    }
}
