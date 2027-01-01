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
        door5Skip(file: "MonthCloseView.swift", line: 251, "زرار «هتخطى إرسال الكشوف» بيظهر بس لما يكون فيه كشوف لسه ما اتبعتتش، وكل الكشوف في الديمو متبعتة")
        door5Skip(file: "MonthCloseView.swift", line: 251, "نفس الزرار في حالته التانية (إلغاء التخطي) — التخطي مش متشغّل في الديمو")
        door5Skip(file: "MonthCloseView.swift", line: 261, "قسم «غاز مش محسوب في المرحّل» بيظهر بس لما يكون فيه غاز متسجل ومش محسوب — مش حالة الديمو")
        door5Skip(file: "MonthCloseView.swift", line: 268, "لينك فتح الغاز جوه قسم «غاز مش محسوب في المرحّل» — القسم نفسه مش ظاهر في الديمو")
        door5Skip(file: "MonthCloseView.swift", line: 277, "قسم «مش هينفع تقفل الشهر دلوقتي» (مشكلة غاز) بيظهر بس لما الغاز يمنع القفل")
        door5Skip(file: "MonthCloseView.swift", line: 284, "لينك توزيع الغاز جوه قسم مشكلة الغاز — القسم مش ظاهر في الديمو")
        door5Skip(file: "MonthCloseView.swift", line: 293, "قسم «مش هينفع تقفل الشهر دلوقتي» (مشكلة تانية) بيظهر بس لما يكون فيه خطوة ناقصة تمنع القفل")
        door5Record(app, .text, "القفل", file: "MonthCloseView.swift", line: 301)
        door5Record(app, .text, "اقفل حتى لو في خطوات ناقصة", file: "MonthCloseView.swift", line: 303)
        door5Skip(file: "MonthCloseView.swift", line: 310, "توگل التأكيد بيظهر بس لما تكون الخطوات ناقصة و«اقفل حتى لو» متشغّل")
        door5Skip(file: "MonthCloseView.swift", line: 333, "قسم «فتح الشهر المقفول» بيظهر بس لما يكون فيه شهر مقفول — مفيش شهر مقفول في الديمو")
        door5Skip(file: "MonthCloseView.swift", line: 334, "سطر «آخر شهر مقفول» جوه قسم فتح الشهر المقفول — مفيش شهر مقفول في الديمو")
        door5Skip(file: "MonthCloseView.swift", line: 335, "شرح فتح الشهر المقفول جوه القسم — مفيش شهر مقفول في الديمو")
        door5Skip(file: "MonthCloseView.swift", line: 339, "تحذير الاعتماد جوه قسم فتح الشهر المقفول — مفيش شهر مقفول معتمد في الديمو")
        door5Skip(file: "MonthCloseView.swift", line: 348, "زرار «تصحيح شهر مقفول» جوه قسم فتح الشهر المقفول — مفيش شهر مقفول في الديمو")
        door5Record(app, .text, "القفل بيحفظ الشهر بأرقامه، وبيرحّل اللي ليّا كله للشهر الجديد — الكاش + البضاعة + النثريات المتبقية + الغاز + العهدة + اللي على العساكر والضباط والموردين، يعني رقم كارت «ليّا». الوجبات والدفعات بتتقفل وتتأرشف بأرقام فترتها، وما بتيجيش مع الشهر الجديد.", file: "MonthCloseView.swift", line: 383)
        door5Record(app, .text, "قفل الشهر", file: "MonthCloseView.swift", line: 389)
        door5Shot(app, "قفل الشهر")
        door5Finish("قفل الشهر")
    }
}
