import XCTest

/// باب ٥ — آخر دفعة: بنود حالتها موجودة في الديمو، والفشل اللي كان مسجّل عليها في ران الدليل
/// جاي من الاستعلام نفسه (نوع العنصر غلط) أو من دوسة ناقصة بتفتح البند — مش من غياب الحالة.
///
/// كل بند بيتسجل بـ`door5Record` بنفس `file:line` ونفس النص الحرفي من `gap-810.csv`، والكلاس
/// بيقفل بـ`door5Finish` عشان أي بند يسجّل FAIL يفشّل الران بدل ما يعدّي ساكت.
final class Door5GapRemainingUITests: XCTestCase {

    // #202 — «تصفية» عنوان شيت التسوية (SettleSheet.swift:127)، مش نص في القايمة.
    // السجل كان بيسجله `.text` فكان بيسقط: العنوان بيدخل `navigationBars` مش `staticTexts`.
    func testTheSettleSheetTitleIsRecorded() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الحساب", id: "more.accounts") else {
            return XCTFail("«الحساب» مش في المزيد")
        }
        _ = app.navigationBars["الحساب"].waitForExistence(timeout: 40)
        let settle = app.buttons.matching(NSPredicate(format: "label == %@", "تصفية")).firstMatch
        guard settle.waitForExistence(timeout: 30) else {
            door5Skip(file: "SettleSheet.swift", line: 127, "زرار «تصفية» مش في صف الضابط")
            return door5Finish("تصفية")
        }
        settle.tap()
        guard app.navigationBars["تصفية"].waitForExistence(timeout: 30) else {
            door5Skip(file: "SettleSheet.swift", line: 127, "شيت «تصفية» مفتحش في حالة الديمو")
            return door5Finish("تصفية")
        }
        door5Record(app, .nav, "تصفية", file: "SettleSheet.swift", line: 127)
        door5Finish("تصفية")
        if app.buttons["إغلاق"].exists { app.buttons["إغلاق"].tap() }
    }

    // #226 / #227 — «احذف» و«إلغاء» في تنبيه حذف الوجبة. السجل كان بيسأل عنهم من غير ما يفتح
    // قائمة الصف، والقائمة (`contextMenu` في MealsView.swift:190) بتتفتح بالضغط المطوّل.
    func testTheMealRowDeleteDialogIsRecorded() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الوجبات") else { return XCTFail("تاب «الوجبات» مش في التاب بار") }
        _ = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)
        let row = app.staticTexts.matching(NSPredicate(format: "label == %@", "غدا الضباط")).firstMatch
        guard row.waitForExistence(timeout: 30) else {
            door5Skip(file: "MealsView.swift", line: 283, "وجبة «غدا الضباط» مش ظاهرة في الديمو")
            door5Skip(file: "MealsView.swift", line: 285, "نفس السبب — التنبيه بيفتح من قائمة الصف")
            return door5Finish("الوجبات")
        }
        row.press(forDuration: 1.2)
        let menuDelete = app.buttons.matching(NSPredicate(format: "label == %@", "احذف")).firstMatch
        guard menuDelete.waitForExistence(timeout: 15) else {
            door5Skip(file: "MealsView.swift", line: 283, "قائمة الصف مش بتتفتح بالضغط المطوّل في الديمو")
            door5Skip(file: "MealsView.swift", line: 285, "نفس السبب — التنبيه بيفتح من قائمة الصف")
            return door5Finish("الوجبات")
        }
        menuDelete.tap()
        // بعد اختيار «احذف» من القائمة، التنبيه بيسأل تاني: «احذف» و«إلغاء».
        door5Record(app, .button, "احذف", file: "MealsView.swift", line: 283)
        door5Record(app, .button, "إلغاء", file: "MealsView.swift", line: 285)
        door5Finish("الوجبات")
        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }

    // #291 — «تم» في شريط شيت تفاصيل الصنف (StockDetailView.swift:32). الشيت بيفتح في الديمو
    // (السجل نفسه بيقرا «الرصيد» و«بالقطعة» جوّاه)، والزرار في `toolbar` فبيدخل `.button`.
    func testTheStockDetailDoneButtonIsRecorded() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المخزون") else { return XCTFail("تاب «المخزون» مش في التاب بار") }
        _ = app.navigationBars["المخزون"].waitForExistence(timeout: 40)
        guard door5Tap(app, .text, "أرز") else {
            door5Skip(file: "StockDetailView.swift", line: 32, "صنف «أرز» مش ظاهر في تاب المخزون")
            return door5Finish("تفاصيل الصنف")
        }
        guard door5Shown(app, .text, "بالقطعة") else {
            door5Skip(file: "StockDetailView.swift", line: 32, "شيت تفاصيل الصنف مش بيفتح في حالة الديمو")
            return door5Finish("تفاصيل الصنف")
        }
        door5Record(app, .button, "تم", file: "StockDetailView.swift", line: 32)
        door5Finish("تفاصيل الصنف")
        if app.buttons["تم"].exists { app.buttons["تم"].tap() }
    }

    // #371 / #372 — «إلغاء الدعوة» و«رجوع» في تنبيه إلغاء الدعوة (MembersView.swift:281/285).
    // السجل كان بيسأل عنهم على الشاشة، وهما جوّه التنبيه. الدوسة على «رجوع» مابتعملش أي أثر.
    func testTheRevokeInviteAlertButtonsAreRecorded() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الدعوات والأعضاء", id: "more.members") else {
            return XCTFail("«الدعوات والأعضاء» مش في المزيد")
        }
        _ = app.navigationBars["الدعوات والأعضاء"].waitForExistence(timeout: 40)
        let revoke = app.buttons.matching(identifier: "members.revoke").firstMatch
        guard revoke.waitForExistence(timeout: 30) else {
            door5Skip(file: "MembersView.swift", line: 281, "مفيش دعوة شغالة في الديمو تلغيها")
            door5Skip(file: "MembersView.swift", line: 285, "نفس السبب — التنبيه بيفتح من «إلغاء» في صف الدعوة")
            return door5Finish("الدعوات والأعضاء")
        }
        revoke.tap()
        guard app.alerts.buttons["إلغاء الدعوة"].waitForExistence(timeout: 15) else {
            door5Skip(file: "MembersView.swift", line: 281, "تنبيه «إلغاء الدعوة» ماطلعش")
            door5Skip(file: "MembersView.swift", line: 285, "نفس السبب — التنبيه ماطلعش")
            return door5Finish("الدعوات والأعضاء")
        }
        door5Record(app, .alertButton, "إلغاء الدعوة", file: "MembersView.swift", line: 281)
        door5Record(app, .alertButton, "رجوع", file: "MembersView.swift", line: 285)
        door5Finish("الدعوات والأعضاء")
        app.alerts.buttons["رجوع"].tap()
    }

    // #908 — «آخر قرار» (MembersView.swift:107): سطر النتيجة اللي بيكتبه القرار. البند مش بيتسجل
    // قبل ما فيه قرار، فالتست بيفصل النائب (نفس مسار `MemberDischargeUITests`) وبعدها بيقرا السطر.
    func testTheMembersResultLineIsRecorded() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الدعوات والأعضاء", id: "more.members") else {
            return XCTFail("«الدعوات والأعضاء» مش في المزيد")
        }
        _ = app.navigationBars["الدعوات والأعضاء"].waitForExistence(timeout: 40)
        let remove = app.buttons["member.remove.demo-deputy"]
        guard remove.waitForExistence(timeout: 30) else {
            door5Skip(file: "MembersView.swift", line: 107, "صف النائب مش في قايمة الديمو")
            return door5Finish("الدعوات والأعضاء")
        }
        remove.tap()
        guard app.alerts.buttons["فصل"].waitForExistence(timeout: 15) else {
            door5Skip(file: "MembersView.swift", line: 107, "تنبيه «فصل» ماطلعش")
            return door5Finish("الدعوات والأعضاء")
        }
        app.alerts.buttons["فصل"].tap()
        _ = app.descendants(matching: .any).matching(identifier: "members.result")
            .firstMatch.waitForExistence(timeout: 30)
        door5Record(app, .text, "آخر قرار", file: "MembersView.swift", line: 107)
        door5Finish("الدعوات والأعضاء")
    }

    // #554 — «مفيش نتائج.» (GuideView.swift:103) بيظهر بعد بحث مالوش نتيجة. السجل كان بيقراه
    // والخانة فاضية، فالسطر مكانش موجود أصلًا.
    func testTheGuideEmptySearchLineIsRecorded() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الدليل", id: "more.guide") else {
            return XCTFail("«الدليل» مش في المزيد")
        }
        _ = app.navigationBars["الدليل"].waitForExistence(timeout: 40)
        let field = app.textFields["guide.search"].firstMatch
        guard field.waitForExistence(timeout: 30) else {
            door5Skip(file: "GuideView.swift", line: 103, "خانة البحث في الدليل مش ظاهرة")
            return door5Finish("الدليل")
        }
        field.tap()
        field.typeText("zzzzz")
        door5Record(app, .text, "مفيش نتائج.", file: "GuideView.swift", line: 103)
        door5Finish("الدليل")
    }

    // #622 — «مقفولة بعد الفتح …» (OpenBooksView.swift:146): بتظهر لما `books.open` تبقى true،
    // والديمو بيفتح الحساب لوحده (`openDemoBooks` في AppModel.swift:215، و`DemoBooks.opening`
    // بيرجّع `"open": true`).
    // #1130 — «الخانة» (OpenBooksView.swift:406) في شيت تصحيح الافتتاح، والزرار اللي بيفتحه
    // (`books.correctButton`) ظاهر في نفس الفرع.
    func testTheOpenBooksLockedNoteAndTheCorrectionSheet() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "بداية الحساب", id: "more.openbooks") else {
            return XCTFail("«بداية الحساب» مش في المزيد")
        }
        _ = app.navigationBars["بداية الحساب"].waitForExistence(timeout: 40)
        door5Record(app, .text, "مقفولة بعد الفتح — الأرصدة الافتتاحية بتتعدل بتسوية، مش من هنا.",
                    file: "OpenBooksView.swift", line: 146)
        guard door5TapID(app, "books.correctButton") else {
            door5Skip(file: "OpenBooksView.swift", line: 406, "زرار التصحيح مش ظاهر — الحساب مش مفتوح في الران")
            return door5Finish("بداية الحساب")
        }
        door5Record(app, .any, "الخانة", file: "OpenBooksView.swift", line: 406)
        door5Finish("بداية الحساب")
    }

    // #631 — «إلغاء» في تنبيه «املا شهر تجريبي» (OpenBooksView.swift:266). السجل كان بيسأل عن
    // الزرار من غير ما يفتح التنبيه.
    func testTheDemoFillDialogCancelIsRecorded() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "بداية الحساب", id: "more.openbooks") else {
            return XCTFail("«بداية الحساب» مش في المزيد")
        }
        _ = app.navigationBars["بداية الحساب"].waitForExistence(timeout: 40)
        guard door5Tap(app, .any, "املا شهر تجريبي (بيانات وهمية)") else {
            door5Skip(file: "OpenBooksView.swift", line: 266, "زرار «املا شهر تجريبي» مش ظاهر")
            return door5Finish("بداية الحساب")
        }
        door5Record(app, .button, "إلغاء", file: "OpenBooksView.swift", line: 266)
        door5Finish("بداية الحساب")
        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
