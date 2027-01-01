import XCTest

/// باب ٥ — مسح شاشة «الوجبات» (MealsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MealsView.swift:<سطر> PASS|FAIL.
final class Door5SweepMealsViewUITests: XCTestCase {

    func testTheMealsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الوجبات") else {
            return XCTFail("تاب «الوجبات» مش في التاب بار")
        }
        _ = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)
        door5Skip(file: "MealsView.swift", line: 228, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 233, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 239, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 246, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 283, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 285, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 450, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 471, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "جنيه", file: "MealsView.swift", line: 569)
        door5Skip(file: "MealsView.swift", line: 576, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 649, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 659, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 663, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 810, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 818, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 831, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 832, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 852, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 873, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 877, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 893, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 894, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 897, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 904, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 905, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 909, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 916, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 940, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 958, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 975, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 975, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MealsView.swift", line: 1035, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Shot(app, "الوجبات")
        door5Finish("الوجبات")
    }
}
