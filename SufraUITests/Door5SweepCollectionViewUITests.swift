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
        door5Record(app, .button, "كامل", file: "CollectionView.swift", line: 124)
        door5Record(app, .text, "التسجيل", file: "CollectionView.swift", line: 196)
        door5Record(app, .text, "الفلوس استلمها مين؟", file: "CollectionView.swift", line: 199)
        door5Record(app, .button, "تسجيل التحصيل", file: "CollectionView.swift", line: 257)
        door5Record(app, .text, "اتسجل ✓ —", file: "CollectionView.swift", line: 268)
        door5Record(app, .text, "التحصيل", file: "CollectionView.swift", line: 284)
        door5Shot(app, "التحصيل")
        door5Finish("التحصيل")
    }
}
