import XCTest

/// باب ٥ — مسح شاشة «قفل الشهر» (MonthCloseView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MonthCloseView.swift:<سطر> PASS|FAIL.
final class Door5SweepMonthCloseViewUITests: XCTestCase {

    func testTheMonthCloseViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "قفل الشهر", id: "more.monthclose") else {
            return XCTFail("«قفل الشهر» مش في المزيد")
        }
        _ = app.navigationBars["قفل الشهر"].waitForExistence(timeout: 40)
        door5Skip(file: "MonthCloseView.swift", line: 173, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonthCloseView.swift", line: 173, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonthCloseView.swift", line: 173, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonthCloseView.swift", line: 174, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonthCloseView.swift", line: 177, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "خطوات القفل", file: "MonthCloseView.swift", line: 189)
        door5Skip(file: "MonthCloseView.swift", line: 211, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonthCloseView.swift", line: 221, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Skip(file: "MonthCloseView.swift", line: 229, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Record(app, .text, "الخطوات اللي بتتعلّم بإيدك", file: "MonthCloseView.swift", line: 237)
        door5Record(app, .button, "خلّصت الجرد", file: "MonthCloseView.swift", line: 239)
        door5Record(app, .text, "افتح إرسال الكشوف", file: "MonthCloseView.swift", line: 247)
        door5Record(app, .text, "إلغاء تخطي إرسال الكشوف", file: "MonthCloseView.swift", line: 251)
        door5Record(app, .text, "هتخطى إرسال الكشوف", file: "MonthCloseView.swift", line: 251)
        door5Record(app, .text, "غاز مش محسوب في المرحّل", file: "MonthCloseView.swift", line: 261)
        door5Record(app, .text, "غاز الأنبوبة — افتحها أو سجّل إن الباقي خلص", file: "MonthCloseView.swift", line: 268)
        door5Record(app, .text, "مش هينفع تقفل الشهر دلوقتي", file: "MonthCloseView.swift", line: 277)
        door5Record(app, .text, "غاز الأنبوبة — وزّع التكلفة على الوجبات", file: "MonthCloseView.swift", line: 284)
        door5Record(app, .text, "مش هينفع تقفل الشهر دلوقتي", file: "MonthCloseView.swift", line: 293)
        door5Record(app, .text, "القفل", file: "MonthCloseView.swift", line: 301)
        door5Record(app, .text, "اقفل حتى لو في خطوات ناقصة", file: "MonthCloseView.swift", line: 303)
        door5Record(app, .text, "أكد إنك عايز تقفل بالخطوات الناقصة", file: "MonthCloseView.swift", line: 310)
        door5Record(app, .text, "فتح الشهر المقفول", file: "MonthCloseView.swift", line: 333)
        door5Record(app, .text, "آخر شهر مقفول", file: "MonthCloseView.swift", line: 334)
        door5Record(app, .text, "القفل بياخد نسخة من الشهر قبل ما يرحّله. لو فيه غلط، فتحه بيرجّع الوجبات والدفعات والعدّ والأرصدة والمرحّل زي ما كانوا بالظبط، ويمسح القفل. العملية نفسها بتتسجل في «تراجع عن آخر عملية».", file: "MonthCloseView.swift", line: 335)
        door5Record(app, .text, "الشهر ده معتمد في الأرشيف. فك الاعتماد الأول وبعدها افتحه.", file: "MonthCloseView.swift", line: 339)
        door5Record(app, .button, "تصحيح شهر مقفول", file: "MonthCloseView.swift", line: 348)
        door5Record(app, .text, "القفل بيحفظ الشهر بأرقامه، وبيرحّل اللي ليّا كله للشهر الجديد — الكاش + البضاعة + النثريات المتبقية + الغاز + العهدة + اللي على العساكر والضباط والموردين، يعني رقم كارت «ليّا». الوجبات والدفعات بتتقفل وتتأرشف بأرقام فترتها، وما بتيجيش مع الشهر الجديد.", file: "MonthCloseView.swift", line: 383)
        door5Record(app, .text, "قفل الشهر", file: "MonthCloseView.swift", line: 389)
        door5Shot(app, "قفل الشهر")
        door5Finish("قفل الشهر")
    }
}
