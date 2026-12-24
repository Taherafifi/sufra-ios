import XCTest
@testable import Sufra

/// الحارس: `updateMeal` بيكتب الإجمالي من الـdraft، فأي وجبة سطورها مش متفقة مع إجماليها المسجّل
/// كانت بتتغيّر فلوسها بمجرد فتحها وحفظها — من غير ما حد يلمس رقم.
@MainActor
final class MealTotalGuardTests: XCTestCase {

    /// وجبة واحدة، سطورها بتجمع `lineQty × 100`، وإجماليها المسجّل `total`.
    private func model(lineQty: Double, total: Double) -> AppModel {
        let m = AppModel()
        m.enterDemo(role: "owner")
        var raw = m.rawDoc
        raw["officers"] = [["id": "o1", "name": "سالم", "dep": 0, "req": 0, "ph": "", "pat": [:], "from": ""]]
        // يوم الوجبة من يوم الديمو نفسه، مش تاريخ مكتوب: `perStart` في الديمو بقى بيتزح مع
        // النهاردة (DemoData.shifted)، فتاريخ ثابت زي 2026-12-10 بيقع قبل بداية الشهر بعد
        // ما اليوم يتقدّم، والحارس بيرفض الحفظ بحجة الشهر المقفول (ران #438).
        raw["meals"] = [[
            "id": "m1", "date": DemoData.today, "t": "l", "name": "غدا",
            "total": total, "eaters": ["o1"],
            "ings": [["n": "أرز", "s": "b", "use": lineQty, "q": lineQty, "p": 100, "b": ""]],
        ]]
        raw["settle"] = [[String: Any]]()
        m.applyDemo(raw)
        return m
    }

    private func fingerprint(_ m: AppModel) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: m.rawDoc,
                                                     options: [.sortedKeys]) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private func firstMeal(_ m: AppModel) throws -> Meal {
        try XCTUnwrap(m.doc.meals.first)
    }

    /// سطور أقل من الإجمالي: مرفوض، والفرق متسمّى، ومفيش كتابة.
    func testLinesBelowTheRecordedTotalAreRefused() async throws {
        let m = model(lineQty: 2, total: 300)      // ٢٠٠ مقابل ٣٠٠
        let meal = try firstMeal(m)
        let before = fingerprint(m)

        let ok = await m.updateMeal(meal, draft: MealDraft(meal: meal))

        XCTAssertFalse(ok, "الحفظ عدّى والفرق ١٠٠ جنيه")
        XCTAssertTrue((m.error ?? "").contains("100"), m.error ?? "")
        XCTAssertEqual(fingerprint(m), before, "الرفض كتب في المستند")
    }

    /// سطور أكبر من الإجمالي: نفس الرفض.
    func testLinesAboveTheRecordedTotalAreRefused() async throws {
        let m = model(lineQty: 5, total: 300)      // ٥٠٠ مقابل ٣٠٠
        let meal = try firstMeal(m)
        let before = fingerprint(m)

        let ok = await m.updateMeal(meal, draft: MealDraft(meal: meal))

        XCTAssertFalse(ok)
        XCTAssertTrue((m.error ?? "").contains("200"), m.error ?? "")
        XCTAssertEqual(fingerprint(m), before)
    }

    /// متفقة: التعديل بيعدي وبيتكتب.
    func testMatchingLinesPass() async throws {
        let m = model(lineQty: 3, total: 300)
        let meal = try firstMeal(m)
        var draft = MealDraft(meal: meal)
        draft.name = meal.name + " معدّلة"

        let ok = await m.updateMeal(meal, draft: draft)

        XCTAssertTrue(ok, "تعديل سليم اترفض: \(m.error ?? "")")
        XCTAssertEqual(m.doc.meals.first { $0.id == meal.id }?.name, draft.name)
    }

    /// الصف مخزّن غلط، بس اللي بيعدّل وصّل السطور للمبلغ المسجّل: بيعدي، والمبلغ ما بيتغيّرش.
    func testFixingTheLinesToTheRecordedTotalPasses() async throws {
        let m = model(lineQty: 2, total: 300)
        let meal = try firstMeal(m)
        var draft = MealDraft(meal: meal)
        draft.lines[0].q = "3"                      // ٣٠٠ = المسجّل
        let before = FinanceEngine.cash(m.doc)

        let ok = await m.updateMeal(meal, draft: draft)

        XCTAssertTrue(ok, "التصليح اترفض: \(m.error ?? "")")
        let after = try XCTUnwrap(m.doc.meals.first { $0.id == meal.id }?.total)
        XCTAssertEqual(after, 300, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.cash(m.doc), before, accuracy: 0.001)
    }
}
