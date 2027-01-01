import XCTest

/// باب ٥ — مسح شاشة «المخزون» (InventoryView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM InventoryView.swift:<سطر> PASS|FAIL.
final class Door5SweepInventoryViewUITests: XCTestCase {

    func testTheInventoryViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المخزون") else {
            return XCTFail("تاب «المخزون» مش في التاب بار")
        }
        _ = app.navigationBars["المخزون"].waitForExistence(timeout: 40)
        door5Skip(file: "InventoryView.swift", line: 68, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "المخزون", file: "InventoryView.swift", line: 110)
        door5Skip(file: "InventoryView.swift", line: 117, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "جنيه في المخزن", file: "InventoryView.swift", line: 172)
        door5Skip(file: "InventoryView.swift", line: 203, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "InventoryView.swift", line: 216, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "محتاج انتباه", file: "InventoryView.swift", line: 239)
        door5Skip(file: "InventoryView.swift", line: 253, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "InventoryView.swift", line: 260, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "موجود في المخزن", file: "InventoryView.swift", line: 297)
        door5Record(app, .text, "باقي: بيتخصم من استهلاك الوجبات", file: "InventoryView.swift", line: 322)
        door5Record(app, .text, "الرصيد = اللي اتشترى − اللي اتصرف في الوجبات المسجلة. لو الرصيد الفعلي مختلف، الجرد بيعدّله.", file: "InventoryView.swift", line: 352)
        door5Shot(app, "المخزون")
        door5Finish("المخزون")
    }
}
