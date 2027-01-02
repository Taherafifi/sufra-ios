import XCTest

/// باب ٥ — الدفعة التانية: بنود شرطها بيتحقق بدوسة أو اختيار، مش حالة ديمو.
///
/// كل بند بيتسجّل بـ`door5Record` بنفس `file:line` ونفس النص من `gap-810.csv`. اللي جوّه تنبيه
/// بيتسأل بـ`.sheetButton`/`.alertButton` (زرار التنبيه نفسه، مش زرار الصف اللي بنفس الليبل).

/// الحساب — مفتاح العرض: `AccountsView.swift:48` `Picker("العرض")` وخياره :49 «كروت».
/// الديمو فيه ضباط، فالمفتاح ظاهر (الفرع التاني بتاع `if accounts.rows.isEmpty`).
final class Door5GapAccountsPickerUITests: XCTestCase {

    func testTheViewPickerRecordsItsLabelAndCardsOption() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.accounts", title: "الحساب") } catch {
            return XCTFail("«الحساب» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["الحساب"].waitForExistence(timeout: 40), "الحساب مافتحش")

        // اللابل بيتجمع مع القيمة («العرض، كروت»)، فالبند بيتسأل بالاحتواء على كلمته.
        door5Record(app, .contains, "العرض", file: "AccountsView.swift", line: 48)
        door5Record(app, .button, "كروت", file: "AccountsView.swift", line: 49)
        door5Finish("الحساب — مفتاح العرض")
    }
}

/// حسابي ← تغيير الإيميل: زرار «تأكيد كلمة السر» (AccountView.swift:221) وخانة كلمة السر
/// الحالية (:216، `SecureField` بنفس نص عنوان القسم فوقيها).
final class Door5GapChangeEmailUITests: XCTestCase {

    func testTheEmailScreenRecordsItsPasswordFieldAndConfirmButton() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.account", title: "حسابي") } catch {
            return XCTFail("«حسابي» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["حسابي"].waitForExistence(timeout: 40), "حسابي مافتحش")

        // الصف في «حسابي» مكتوب «تغيير إيميل الدخول» (`AccountView.swift:89`)، و«تغيير الإيميل»
        // هو عنوان الشاشة اللي جوه (`:274`) — البحث بالعنوان مش بيلاقي الصف.
        var swipes = 0
        while !app.staticTexts["تغيير إيميل الدخول"].exists && swipes < 10 { app.swipeUp(); swipes += 1 }
        let row = app.staticTexts["تغيير إيميل الدخول"].firstMatch
        guard row.waitForExistence(timeout: 20) else { return XCTFail("صف «تغيير الإيميل» مش في حسابي") }
        row.tap()
        guard app.navigationBars["تغيير الإيميل"].waitForExistence(timeout: 30) else {
            return XCTFail("شاشة «تغيير الإيميل» مافتحتش")
        }

        door5Record(app, .secure, "كلمة السر الحالية", file: "AccountView.swift", line: 228)
        door5Record(app, .button, "تأكيد كلمة السر", file: "AccountView.swift", line: 245)
        door5Finish("تغيير الإيميل")
    }
}

/// السلة — `SUFRA_DEMO_TRASH=1` بيحط صف، ففرع «فيها حاجة» هو الظاهر وفيه زرار «تفريغ السلة».
/// TrashView.swift:122.
final class Door5GapTrashEmptyButtonUITests: XCTestCase {

    func testTheTrashWithARowRecordsTheEmptyButton() {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launchEnvironment["SUFRA_DEMO_TRASH"] = "1"
        app.launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية مافتحتش")
        guard app.tapTab("المخزون") else { return XCTFail("تاب «المخزون» مش في الشريط") }
        let more = app.buttons["inventory.more"]
        guard more.waitForExistence(timeout: 40) else { return XCTFail("منيو المخزون مش ظاهر") }
        more.tap()
        let bin = app.buttons["السلة"]
        guard bin.waitForExistence(timeout: 20) else { return XCTFail("«السلة» مش في المنيو") }
        bin.tap()
        guard app.navigationBars["السلة"].waitForExistence(timeout: 40) else { return XCTFail("السلة مافتحتش") }

        var swipes = 0
        while !app.buttons["تفريغ السلة"].exists && swipes < 6 { app.swipeUp(); swipes += 1 }
        door5Record(app, .button, "تفريغ السلة", file: "TrashView.swift", line: 122)
        door5Finish("السلة — تفريغ")
    }
}

/// المشتريات — شيت «مشتريات جديدة».
/// PurchasesView.swift:946 «المبلغ المدفوع» بيظهر لما وضع الدفع يبقى «دفعت جزء» (`draft.mode == "p"`،
/// والاختيار في منيو `buy.payMode` بـid `buy.mode.p`)، و:958 «اشتريناها من / اللي دفع» ظاهر في
/// الوضع الافتراضي.
final class Door5GapPurchaseModeUITests: XCTestCase {

    func testThePurchaseSheetRecordsThePaidPartAndWhoFields() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المشتريات") else { return XCTFail("تاب «المشتريات» مش في الشريط") }
        let add = app.buttons["buy.add"]
        guard add.waitForExistence(timeout: 30) else { return XCTFail("زرار + مش في المشتريات") }
        add.tap()
        guard app.navigationBars["مشتريات جديدة"].waitForExistence(timeout: 30) else {
            return XCTFail("شيت «مشتريات جديدة» مافتحش")
        }

        door5Record(app, .textfield, "اشتريناها من / اللي دفع", file: "PurchasesView.swift", line: 958)

        let mode = app.buttons["buy.payMode"]
        guard mode.waitForExistence(timeout: 20) else { return XCTFail("منيو وضع الدفع مش ظاهر") }
        mode.tap()
        let part = app.buttons["buy.mode.p"]
        guard part.waitForExistence(timeout: 20) else { return XCTFail("خيار «دفعت جزء» مش في المنيو") }
        part.tap()
        door5Record(app, .textfield, "المبلغ المدفوع", file: "PurchasesView.swift", line: 946)
        door5Finish("مشتريات جديدة — وضع الدفع")
    }
}

/// فحص الجهاز — بعد ما الفحص يخلص، قسم «التقرير» وزرار «شارك التقرير» بيظهروا.
/// DeviceCheckView.swift:64 «التقرير» · :66 «شارك التقرير».
final class Door5GapDeviceCheckUITests: XCTestCase {

    func testTheDeviceCheckReportRecordsItsSectionAndShareButton() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.devicecheck", title: "فحص الجهاز") } catch {
            return XCTFail("«فحص الجهاز» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["فحص الجهاز"].waitForExistence(timeout: 40), "فحص الجهاز مافتحش")

        let run = app.buttons["ابدأ الفحص"]
        guard run.waitForExistence(timeout: 30) else { return XCTFail("زرار «ابدأ الفحص» مش ظاهر") }
        // قبل أي فحص: «ابدأ الفحص» (نفس السطر :55، نص تاني).
        door5Record(app, .button, "ابدأ الفحص", file: "DeviceCheckView.swift", line: 55)
        run.tap()
        // بعد ما الفحص يخلص، نفس الزرار بيبقى «أعد الفحص».
        door5Record(app, .button, "أعد الفحص", file: "DeviceCheckView.swift", line: 55)
        guard app.staticTexts["التقرير"].waitForExistence(timeout: 120) else {
            return XCTFail("الفحص ماخلصش، فقسم «التقرير» مظهرش")
        }
        door5Record(app, .text, "التقرير", file: "DeviceCheckView.swift", line: 64)
        // «شارك التقرير» جوه `ShareLink` (`DeviceCheckView.swift:65-67`)، فالعنصر زرار مش staticText.
        door5Record(app, .button, "شارك التقرير", file: "DeviceCheckView.swift", line: 66)
        door5Finish("فحص الجهاز")
    }
}

/// تفاصيل شراء ← تنبيه «تحذف المشتريات دي؟».
/// BuyDetailView.swift:61 «إلغاء» · :63 رسالة التنبيه. التنبيه بيتفتح من `buy.detail.delete`.
final class Door5GapBuyDeleteDialogUITests: XCTestCase {

    func testTheDeleteDialogRecordsItsCancelAndMessage() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المشتريات") else { return XCTFail("تاب «المشتريات» مش في الشريط") }
        XCTAssertTrue(app.navigationBars["المشتريات"].waitForExistence(timeout: 40), "المشتريات مافتحتش")

        // الـidentifier محطوط على حاوية `.accessibilityElement(children: .contain)`
        // (`PurchasesView.swift:578-580`)، فالصف مش زرار — البحث بـ`descendants(.any)` زي التست
        // الشغال (`SufraShotsCoverageTests.swift:203-206`).
        let row = app.descendants(matching: .any).matching(identifier: "buy.row.b1").firstMatch
        var swipes = 0
        while !row.exists && swipes < 6 { app.swipeUp(); swipes += 1 }
        guard row.waitForExistence(timeout: 30) else { return XCTFail("صف المشترى b1 مش ظاهر") }
        row.tap()

        let del = app.buttons["buy.detail.delete"]
        guard del.waitForExistence(timeout: 30) else { return XCTFail("زرار حذف المشترى مش في التفاصيل") }

        // قبل الدوسة: سحب لحد ما الزرار يبقى قابل للدوس فعلًا (`isHittable`)، والدوسة نفسها
        // إحداثيات لو `tap()` مش مضمون — `tap()` على زرار SwiftUI بيرجّع kAXErrorCannotComplete
        // على السيميوليتور (`SufraShotsCoverageTests.swift:209-215`، ونفس فكرة `TabBarLookup.tapFixed`).
        var scrolls = 0
        while !del.isHittable && scrolls < 6 { app.swipeUp(); scrolls += 1 }
        func tapDelete() {
            if del.isHittable {
                del.tap()
            } else {
                del.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
        }
        tapDelete()

        // التنبيه `confirmationDialog` (`BuyDetailView.swift:59-64`) بيترسم sheet مش alert،
        // فالسؤال على `sheets` الأول وبعدين `alerts` (`.sheetButton`). وسطر تشخيص قبل الـguard
        // بيقول إيه اللي اترسم فعلًا لو التنبيه مافتحش.
        print("UITEST-DIALOG sheets=\(app.sheets.count) alerts=\(app.alerts.count) hittable=\(del.isHittable)")
        let cancelInSheet = app.sheets.buttons.matching(NSPredicate(format: "label == %@", "إلغاء")).firstMatch
        let cancelInAlert = app.alerts.buttons.matching(NSPredicate(format: "label == %@", "إلغاء")).firstMatch
        // الـguard بيدوّر في `sheets` الأول وبعدين `alerts` — نفس ترتيب `.sheetButton`، عشان التنبيه
        // اللي فتح صح مايتحكمش عليه بالفشل.
        func dialogOpen(seconds: TimeInterval) -> Bool {
            if cancelInSheet.waitForExistence(timeout: seconds) { return true }
            return cancelInAlert.waitForExistence(timeout: seconds)
        }
        if !dialogOpen(seconds: 20) {
            tapDelete()
            print("UITEST-DIALOG retry sheets=\(app.sheets.count) alerts=\(app.alerts.count) hittable=\(del.isHittable)")
            guard dialogOpen(seconds: 20) else { return XCTFail("تنبيه الحذف مافتحش") }
        }

        door5Record(app, .sheetButton, "إلغاء", file: "BuyDetailView.swift", line: 61)
        door5Record(app, .text, "الصف بيتشال من الحساب ويفضل في السلة ٣٠ يوم.", file: "BuyDetailView.swift", line: 63)
        if cancelInSheet.exists { cancelInSheet.tap() } else { cancelInAlert.tap() }
        door5Finish("تفاصيل شراء — تنبيه الحذف")
    }
}
