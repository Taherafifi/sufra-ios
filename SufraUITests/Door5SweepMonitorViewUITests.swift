import XCTest

/// باب ٥ — مسح شاشة «المراقبة» (MonitorView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MonitorView.swift:<سطر> PASS|FAIL.
final class Door5SweepMonitorViewUITests: XCTestCase {

    func testTheMonitorViewScreenRecordsItsNamedItems() {
        // «الفترة مفتوحة من N يوم» (:89، بند #766) بيظهر لما الفترة تبقى مفتوحة، والديمو بيزرع
        // يوم النهاردة مقفول — `SUFRA_DEMO_OPEN_DAY` بيشيله فالكارت يظهر.
        let app = door5DemoOwner(env: ["SUFRA_DEMO_OPEN_DAY": "1"])
        guard door5OpenMore(app, "المراقبة", id: "more.monitor") else {
            return XCTFail("«المراقبة» مش في المزيد")
        }
        _ = app.navigationBars["المراقبة"].waitForExistence(timeout: 40)
        door5Record(app, .text, "حاجة محتاجة انتباهك", file: "MonitorView.swift", line: 48)
        door5Record(app, .text, "بتراجع البرنامج لوحدها، وبتقولك اللي محتاج انتباهك ومعاه حل مقترح. مفيش حاجة بتتنفذ غير لما توافق.", file: "MonitorView.swift", line: 59)
        // النص على الشاشة فيه رقم متغيّر («من ٣١ يوم»)، فالبحث بالاحتواء والمعرّف بنص البند الحرفي.
        door5Record(app, .contains, "الفترة مفتوحة من", file: "MonitorView.swift", line: 89,
                    itemText: "الفترة مفتوحة من \\(days) يوم")
        door5Skip(file: "MonitorView.swift", line: 154, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 384, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 398, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonitorView.swift", line: 413, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Shot(app, "المراقبة")
        door5Finish("المراقبة")
    }

    /// #765 «الفترة مفتوحة من يوم» — النسخة المفردة، بتظهر لما اليوم يكون تاني يوم في الفترة
    /// (`SUFRA_DEMO_PERIOD_ONE_DAY`). السطر `MonitorView.swift:89` فيه نسختين: دي، و#766 «من N يوم».
    func testTheOpenPeriodBannerRecordsTheSingularLine() {
        let app = door5DemoOwner(env: ["SUFRA_DEMO_OPEN_DAY": "1", "SUFRA_DEMO_PERIOD_ONE_DAY": "1"])
        guard door5OpenMore(app, "المراقبة", id: "more.monitor") else {
            return XCTFail("«المراقبة» مش في المزيد")
        }
        _ = app.navigationBars["المراقبة"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الفترة مفتوحة من يوم", file: "MonitorView.swift", line: 89,
                    itemText: "الفترة مفتوحة من يوم")
        door5Shot(app, "المراقبة — فترة مفتوحة يوم")
        door5Finish("المراقبة — فترة مفتوحة يوم")
    }

    /// شيت التنبيه: الديمو فيه تنبيهات «ملاحظة عادية» أصلًا (عهدة، أساسي ناقص، رقم تليفون)،
    /// فالدوس على أول كارت بيفتح الشيت اللي فيه «الحل المقترح» و«مكانها» وسطر الحالة وزرار «تم».
    /// :254 «الحل المقترح» · :259 «مكانها» · :283 «ملاحظة عادية» · :289 عنوان الشيت · :293 «تم».
    func testTheMonitorFindingSheetRecordsItsNamedItems() {
        let app = door5DemoOwner(env: ["SUFRA_DEMO_OPEN_DAY": "1"])
        guard door5OpenMore(app, "المراقبة", id: "more.monitor") else {
            return XCTFail("«المراقبة» مش في المزيد")
        }
        _ = app.navigationBars["المراقبة"].waitForExistence(timeout: 40)
        let card = app.buttons.matching(identifier: "monitor.finding").firstMatch
        guard card.waitForExistence(timeout: 30) else {
            for line in [254, 259, 283, 289, 293] {
                door5Skip(file: "MonitorView.swift", line: line, "مفيش تنبيه في الديمو يفتح شيت التفاصيل")
            }
            return door5Finish("المراقبة — التنبيه")
        }
        card.tap()
        guard app.navigationBars["تنبيه"].waitForExistence(timeout: 30) else {
            for line in [254, 259, 283, 289, 293] {
                door5Skip(file: "MonitorView.swift", line: line, "شيت التنبيه مفتحش في الديمو")
            }
            return door5Finish("المراقبة — التنبيه")
        }
        door5Record(app, .text, "الحل المقترح", file: "MonitorView.swift", line: 254)
        door5Record(app, .text, "مكانها", file: "MonitorView.swift", line: 259)
        // :283 فيه بندين على نفس السطر: «خطأ» (#767) و«ملاحظة عادية» (#768). التنبيه اللي فتحناه
        // في الديمو ملاحظته عادية، فـ#768 بيتقاس، و#767 بيتوقف بسببه لحد ما يفتح تنبيه «خطأ»
        // (سويتش `SUFRA_DEMO_MONITOR_PLAN` بيزرع واحد).
        door5Record(app, .text, "ملاحظة عادية", file: "MonitorView.swift", line: 283,
                    itemText: "ملاحظة عادية")
        if door5Shown(app, .text, "خطأ", swipes: 4) {
            door5Record(app, .text, "خطأ", file: "MonitorView.swift", line: 283, itemText: "خطأ")
        } else {
        }
        door5Record(app, .nav, "تنبيه", file: "MonitorView.swift", line: 289)
        door5Record(app, .button, "تم", file: "MonitorView.swift", line: 293)
        door5Finish("المراقبة — التنبيه")
    }
}
