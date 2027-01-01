import XCTest

/// باب ٥ — مسح شاشة «التحصيل» (CollectionView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM CollectionView.swift:<سطر> PASS|FAIL.
final class Door5SweepCollectionViewUITests: XCTestCase {

    func testTheCollectionViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "التحصيل", id: "more.collection") else {
            return XCTFail("«التحصيل» مش في المزيد")
        }
        _ = app.navigationBars["التحصيل"].waitForExistence(timeout: 40)
        door5Record(app, .button, "املا الكل بالمتبقي", file: "CollectionView.swift", line: 83)
        door5Record(app, .text, "الضباط", file: "CollectionView.swift", line: 102)
        door5Record(app, .text, "ضيف الضباط الأول.", file: "CollectionView.swift", line: 103)
        door5Record(app, .button, "كامل", file: "CollectionView.swift", line: 124)
        door5Record(app, .text, "قرار التفريغ", file: "CollectionView.swift", line: 163)
        door5Record(app, .text, "التسجيل", file: "CollectionView.swift", line: 196)
        door5Record(app, .text, "الفلوس استلمها مين؟", file: "CollectionView.swift", line: 199)
        door5Record(app, .text, "تاريخ التحصيل", file: "CollectionView.swift", line: 230)
        door5Record(app, .text, "تاريخ التحصيل", file: "CollectionView.swift", line: 247)
        door5Record(app, .button, "تسجيل التحصيل", file: "CollectionView.swift", line: 257)
        door5Record(app, .text, "اتسجل ✓ —", file: "CollectionView.swift", line: 268)
        door5Record(app, .text, "الدفعة بتتخصم من حساب الضابط في سطره، فمفيش دفعة من غير ضابط. المبلغ اللي بتكتبه قابل للتعديل قبل الحفظ.", file: "CollectionView.swift", line: 278)
        door5Record(app, .text, "التحصيل", file: "CollectionView.swift", line: 284)
        door5Record(app, .text, "إجمالي المتبقي على الضباط", file: "CollectionView.swift", line: 303)
        door5Record(app, .text, "جنيه", file: "CollectionView.swift", line: 311)
        door5Record(app, .text, "الكسور", file: "CollectionView.swift", line: 476)
        door5Record(app, .button, "فرّغ الكسور واملا الخانات", file: "CollectionView.swift", line: 494)
        door5Record(app, .button, "سيبها زي ما هي", file: "CollectionView.swift", line: 501)
        door5Record(app, .text, "بيملا كل اللي عليه متبقي برقمه، ويسيب اللي ملهوش متبقي ويقولك مين اتساب. أي رقم كتبته بنفسك بيتبدّل باللي بيتملى — عدّله قبل ما تسجّل.", file: "CollectionView.swift", line: 504)
        door5Record(app, .text, "قرار التفريغ", file: "CollectionView.swift", line: 508)
        door5Shot(app, "التحصيل")
        door5Finish("التحصيل")
    }
}
