import XCTest

/// باب ٥ — مسح شاشة «الدليل» (GuideView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM GuideView.swift:<سطر> PASS|FAIL.
final class Door5SweepGuideViewUITests: XCTestCase {

    func testTheGuideViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الدليل", id: "more.guide") else {
            return XCTFail("«الدليل» مش في المزيد")
        }
        _ = app.navigationBars["الدليل"].waitForExistence(timeout: 40)
        door5Record(app, .text, "جولة سريعة", file: "GuideView.swift", line: 87)
        door5Record(app, .text, "جولة سريعة", file: "GuideView.swift", line: 91)
        door5Record(app, .text, "خمس خطوات لأول أسبوع، وكل خطوة بتفتح الشاشة اللي بتتكلم عنها. تقدر تمشيها تاني من هنا في أي وقت.", file: "GuideView.swift", line: 95)
        door5Record(app, .text, "الشاشات والقواعد", file: "GuideView.swift", line: 101)
        door5Record(app, .text, "مفيش نتائج.", file: "GuideView.swift", line: 103)
        door5Record(app, .text, "الدليل", file: "GuideView.swift", line: 114)
        door5Record(app, .textfield, "اكتب كلمة: آجل، عهدة، قفل...", file: "GuideView.swift", line: 124)
        door5Record(app, .text, "مكانها:", file: "GuideView.swift", line: 170)
        door5Shot(app, "الدليل")
        door5Finish("الدليل")
    }
}
