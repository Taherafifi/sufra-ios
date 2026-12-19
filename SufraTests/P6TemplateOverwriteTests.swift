import XCTest
@testable import Sufra

/// ٢٠٩ — حفظ قالب بيمسح نسخة قديمة بنفس الاسم بصمت.
///
/// السيناريو (اتكتب قبل الكود): من وجبة مسجّلة اختار «كقالب» باسم قالب موجود → الشاشة تسأل.
/// «سيب القديم» مايكتبش حاجة، «استبدل» يكتب الجديد. اسم جديد مايسألش خالص.
final class P6TemplateOverwriteTests: XCTestCase {

    private func doc(_ names: [String]) -> [String: Any] {
        ["tmpl": names.map { ["id": "t-" + $0, "name": $0, "t": "l", "ings": [], "eaters": []] }]
    }

    func testASavedTemplateWithTheSameNameIsFound() {
        let existing = TemplateEngine.existing(doc(["كفتة", "ملوخية"]), name: "ملوخية")
        XCTAssertEqual(existing?.name, "ملوخية", "القالب الموجود لازم يتلاقى عشان الشاشة تسأل")
        XCTAssertEqual(existing?.id, "t-ملوخية")
    }

    func testANewNameHasNothingToReplace() {
        XCTAssertNil(TemplateEngine.existing(doc(["كفتة"]), name: "بامية"))
        XCTAssertNil(TemplateEngine.existing(doc([]), name: "كفتة"))
        XCTAssertNil(TemplateEngine.existing(doc(["كفتة"]), name: "  "), "اسم فاضي مش اسم")
    }

    func testTheMatchIsTheWholeNameNotPartOfIt() {
        XCTAssertNil(TemplateEngine.existing(doc(["كفتة بالطحينة"]), name: "كفتة"))
    }
}
