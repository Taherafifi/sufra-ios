import XCTest

/// باب ٥ — مسح شاشة «المراقبة» (MonitorView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MonitorView.swift:<سطر> PASS|FAIL — والـref في السجل هو سطر البند.
final class Door5SweepMonitorViewUITests: XCTestCase {

    func testTheMonitorViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "المراقبة", id: "more.monitor") else {
            return XCTFail("«المراقبة» مش في المزيد")
        }
        _ = app.navigationBars["المراقبة"].waitForExistence(timeout: 40)
        door5Record(app, .text, "المراقبة", file: "MonitorView.swift", line: 215)
        door5Record(app, .text, "خطأ", file: "MonitorView.swift", line: 283)
        door5Record(app, .text, "تنبيه", file: "MonitorView.swift", line: 289)
        door5Record(app, .button, "تم", file: "MonitorView.swift", line: 293)
        door5Record(app, .text, "نفّذ", file: "MonitorView.swift", line: 398)
        door5Record(app, .text, "إلغاء", file: "MonitorView.swift", line: 413)
        door5Shot(app, "المراقبة")
        door5Finish("المراقبة")
    }
}
