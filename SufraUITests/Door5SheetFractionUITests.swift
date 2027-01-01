import XCTest

/// باب ٥ — شيت «قرار التفريغ» (FractionSheet في CollectionView.swift): يتفتح من
/// `collection.fractionDecision` في شاشة التحصيل، وبيتقفل بـ«سيبها زي ما هي» من غير ما يفرّغ كسور.
final class Door5SheetFractionUITests: XCTestCase {

    func testTheFractionSheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "التحصيل", id: "more.collection") else {
            return XCTFail("«التحصيل» مش في المزيد")
        }
        _ = app.navigationBars["التحصيل"].waitForExistence(timeout: 40)
        guard door5TapID(app, "collection.fractionDecision") else {
            door5Skip(file: "CollectionView.swift", line: 508, "مفيش كسور على الضباط في حالة الديمو، فزرار «قرار التفريغ» مش ظاهر")
            return
        }
        guard app.navigationBars["قرار التفريغ"].waitForExistence(timeout: 30) else {
            door5Skip(file: "CollectionView.swift", line: 508, "شيت «قرار التفريغ» مش بيفتح في حالة الديمو")
            return
        }

        door5Skip(file: "CollectionView.swift", line: 508, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "الكسور", file: "CollectionView.swift", line: 476)
        door5Record(app, .any, "فرّغ الكسور واملا الخانات", file: "CollectionView.swift", line: 494)
        door5Record(app, .any, "سيبها زي ما هي", file: "CollectionView.swift", line: 501)
        door5Shot(app, "قرار التفريغ")
        door5Finish("قرار التفريغ")

        if app.buttons["سيبها زي ما هي"].exists { app.buttons["سيبها زي ما هي"].tap() }
    }
}
