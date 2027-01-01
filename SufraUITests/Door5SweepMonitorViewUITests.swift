import XCTest

/// باب ٥ — مسح شاشة «المراقبة» (MonitorView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MonitorView.swift:<سطر> PASS|FAIL.
final class Door5SweepMonitorViewUITests: XCTestCase {

    func testTheMonitorViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "المراقبة", id: "more.monitor") else {
            return XCTFail("«المراقبة» مش في المزيد")
        }
        _ = app.navigationBars["المراقبة"].waitForExistence(timeout: 40)
        door5Record(app, .text, "حاجة محتاجة انتباهك", file: "MonitorView.swift", line: 48)
        door5Record(app, .text, "بتراجع البرنامج لوحدها، وبتقولك اللي محتاج انتباهك ومعاه حل مقترح. مفيش حاجة بتتنفذ غير لما توافق.", file: "MonitorView.swift", line: 59)
        door5Skip(file: "MonitorView.swift", line: 89, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 128, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 131, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 154, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 182, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 222, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 254, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 259, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 283, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 283, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 289, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 293, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 384, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 398, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 413, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Shot(app, "المراقبة")
        door5Finish("المراقبة")
    }
}
