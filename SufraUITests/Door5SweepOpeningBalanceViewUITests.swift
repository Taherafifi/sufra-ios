import XCTest

/// باب ٥ — مسح شاشة «رصيد البداية» (OpeningBalanceView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM OpeningBalanceView.swift:<سطر> PASS|FAIL.
final class Door5SweepOpeningBalanceViewUITests: XCTestCase {

    func testTheOpeningBalanceViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "رصيد البداية", id: "more.opening") else {
            return XCTFail("«رصيد البداية» مش في المزيد")
        }
        _ = app.navigationBars["رصيد البداية"].waitForExistence(timeout: 40)
        door5Record(app, .text, "آخر تحديث", file: "OpeningBalanceView.swift", line: 117)
        door5Record(app, .text, "إجمالي الموجود في الخزنة", file: "OpeningBalanceView.swift", line: 122)
        door5Record(app, .text, "في الصندوق", file: "OpeningBalanceView.swift", line: 129)
        door5Record(app, .text, "نفس أرقام كارت التقفيل. الطرف التاني = أساسي الميس اللي دخل الخزنة + رصيد مرحّل + ديون الموردين − هالك وتالف − ضيوف على الميس.", file: "OpeningBalanceView.swift", line: 146)
        door5Record(app, .text, "1. الكاش", file: "OpeningBalanceView.swift", line: 152)
        door5Record(app, .button, "حفظ الكاش والغاز", file: "OpeningBalanceView.swift", line: 165)
        door5Record(app, .text, "ده الكاش اللي في الصندوق بس، من غير الفلوس اللي في إيد حد.", file: "OpeningBalanceView.swift", line: 173)
        door5Record(app, .text, "فلوس كانت مع حد قبل البرنامج: مش استلام عهدة جديد ولا حركة في الخزنة.", file: "OpeningBalanceView.swift", line: 228)
        door5Record(app, .button, "إضافة عجز", file: "OpeningBalanceView.swift", line: 242)
        door5Record(app, .button, "إضافة دين مورد", file: "OpeningBalanceView.swift", line: 270)
        door5Record(app, .text, "اختار", file: "OpeningBalanceView.swift", line: 281)
        door5Record(app, .button, "إضافة فلوس على ضابط", file: "OpeningBalanceView.swift", line: 287)
        door5Shot(app, "رصيد البداية")
        door5Finish("رصيد البداية")
    }
}
