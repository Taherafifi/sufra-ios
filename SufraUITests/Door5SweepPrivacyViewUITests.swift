import XCTest

/// باب ٥ — مسح شاشة «الخصوصية» (PrivacyView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM PrivacyView.swift:<سطر> PASS|FAIL.
final class Door5SweepPrivacyViewUITests: XCTestCase {

    func testThePrivacyViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الخصوصية", id: "more.privacy") else {
            return XCTFail("«الخصوصية» مش في المزيد")
        }
        _ = app.navigationBars["الخصوصية"].waitForExistence(timeout: 40)
        door5Record(app, .text, "اللي بيتخزن", file: "PrivacyView.swift", line: 33)
        door5Record(app, .text, "صور الفواتير", file: "PrivacyView.swift", line: 37)
        door5Record(app, .text, "سؤال الأمان", file: "PrivacyView.swift", line: 45)
        door5Record(app, .text, "الحساب", file: "PrivacyView.swift", line: 63)
        door5Record(app, .text, "حذف حسابي", file: "PrivacyView.swift", line: 73)
        door5Record(app, .text, "حذف الحساب نهائي ومفيش رجوع", file: "PrivacyView.swift", line: 88)
        door5Record(app, .text, "احذف حسابي", file: "PrivacyView.swift", line: 103)
        door5Record(app, .text, "إلغاء", file: "PrivacyView.swift", line: 111)
        door5Record(app, .text, "الخروج", file: "PrivacyView.swift", line: 122)
        door5Record(app, .text, "الخصوصية", file: "PrivacyView.swift", line: 135)
        door5Shot(app, "الخصوصية")
        door5Finish("الخصوصية")
    }
}
