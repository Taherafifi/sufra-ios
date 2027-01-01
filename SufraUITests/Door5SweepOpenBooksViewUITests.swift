import XCTest

/// باب ٥ — مسح شاشة «بداية الحساب» (OpenBooksView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM OpenBooksView.swift:<سطر> PASS|FAIL.
final class Door5SweepOpenBooksViewUITests: XCTestCase {

    func testTheOpenBooksViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "بداية الحساب", id: "more.openbooks") else {
            return XCTFail("«بداية الحساب» مش في المزيد")
        }
        _ = app.navigationBars["بداية الحساب"].waitForExistence(timeout: 40)
        door5Record(app, .text, "فرق لسه", file: "OpenBooksView.swift", line: 120)
        door5Record(app, .text, "مقفولة بعد الفتح — الأرصدة الافتتاحية بتتعدل بتسوية، مش من هنا.", file: "OpenBooksView.swift", line: 146)
        door5Record(app, .text, "عهدة مع مين", file: "OpenBooksView.swift", line: 160)
        door5Record(app, .text, "عجز على مين", file: "OpenBooksView.swift", line: 177)
        door5Record(app, .button, "إضافة عجز", file: "OpenBooksView.swift", line: 185)
        door5Record(app, .text, "فلوس على ضباط من قبل", file: "OpenBooksView.swift", line: 211)
        door5Record(app, .text, "اختار", file: "OpenBooksView.swift", line: 218)
        door5Record(app, .button, "إضافة فلوس على ضابط", file: "OpenBooksView.swift", line: 224)
        door5Record(app, .text, "ضيف الضباط الأول.", file: "OpenBooksView.swift", line: 228)
        door5Record(app, .contains, "الخانة", file: "OpenBooksView.swift", line: 406)
        door5Shot(app, "بداية الحساب")
        door5Finish("بداية الحساب")
    }
}
