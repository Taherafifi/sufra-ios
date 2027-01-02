import XCTest

/// باب ٥ — الدفعة الأولى، الشاشات الباقية اللي بنودها ظاهرة من غير شرط.

/// المخزون — تاب «المخزون».
/// InventoryView.swift:117 «تحديث المخزون» (زرار الشريط) · :203 «جرد موجّه» · :216 «اقترح وجبة من المخزون».
final class Door5GapInventoryUITests: XCTestCase {

    func testTheInventoryActionsRecordTheirLabels() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المخزون") else { return XCTFail("تاب «المخزون» مش في الشريط") }
        XCTAssertTrue(app.navigationBars["المخزون"].waitForExistence(timeout: 40), "المخزون مافتحش")

        door5Record(app, .button, "تحديث المخزون", file: "InventoryView.swift", line: 117)
        // الاتنين `Text` جوه `Button` بـ`.buttonStyle(.plain)` (`InventoryView.swift:200-228`)،
        // فالعنصر زرار. نفس بند :124 بيتسجّل `.button` في `Door5SheetStocktakeUITests.swift:11`.
        door5Record(app, .button, "جرد موجّه", file: "InventoryView.swift", line: 203)
        door5Record(app, .button, "اقترح وجبة من المخزون", file: "InventoryView.swift", line: 216)
        door5Finish("المخزون")
    }
}

/// النثريات — `more.misc`.
/// MiscView.swift:140 «سعر الوجبة من النثريات» · :148 «جنيه».
/// (**:46** «مفيش أنبوبة» مش هنا: النص البديل بيظهر بس لما مفيش أنبوبة، والديمو فيه أنبوبة مفتوحة.)
final class Door5GapMiscUITests: XCTestCase {

    func testThePerMealLineRecordsItsLabelAndUnit() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.misc", title: "النثريات") } catch {
            return XCTFail("«النثريات» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["النثريات"].waitForExistence(timeout: 40), "النثريات مافتحتش")

        door5Record(app, .text, "سعر الوجبة من النثريات", file: "MiscView.swift", line: 140)
        door5Record(app, .text, "جنيه", file: "MiscView.swift", line: 148)
        door5Finish("النثريات")
    }
}

/// الصرف — `more.issues`. الزرار بيعرض «تسجيل الصرف» في وضع الإضافة.
/// IssuesView.swift:206.
final class Door5GapIssuesUITests: XCTestCase {

    func testTheIssueFormRecordsItsSubmitLabel() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.issues", title: "الصرف") } catch {
            return XCTFail("«الصرف» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["الصرف"].waitForExistence(timeout: 40), "الصرف مافتحش")

        var swipes = 0
        while !app.buttons["تسجيل الصرف"].exists && swipes < 10 { app.swipeUp(); swipes += 1 }
        door5Record(app, .button, "تسجيل الصرف", file: "IssuesView.swift", line: 206)
        door5Finish("الصرف")
    }
}

/// التحصيل — `more.collection`.
/// CollectionView.swift:303 «إجمالي المتبقي على الضباط» · :311 «جنيه».
final class Door5GapCollectionUITests: XCTestCase {

    func testTheCollectionHeroRecordsItsLabelAndUnit() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.collection", title: "التحصيل") } catch {
            return XCTFail("«التحصيل» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["التحصيل"].waitForExistence(timeout: 40), "التحصيل مافتحش")

        door5Record(app, .text, "إجمالي المتبقي على الضباط", file: "CollectionView.swift", line: 303)
        door5Record(app, .text, "جنيه", file: "CollectionView.swift", line: 311)
        door5Finish("التحصيل")
    }
}

/// مراجعة الأرقام (`more.audit`) والمراجع (`more.references`) — نفس الملف.
/// AuditView.swift:90 «إعادة الفحص» · :103 «الفحوص السبعة» (شاشة مراجعة الأرقام)
/// · :294 «جمّعها بالقسم» · :298 جملة التجميع · :342 «المراجع» (عنوان شاشة المراجع).
final class Door5GapAuditUITests: XCTestCase {

    private func openMore(_ app: XCUIApplication, id: String, title: String, nav: String) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow(id, title: title) } catch { return false }
        return app.navigationBars[nav].waitForExistence(timeout: 40)
    }

    func testTheAuditScreenRecordsItsRunButtonAndSectionHead() {
        let app = door5DemoOwner()
        guard openMore(app, id: "more.audit", title: "مراجعة الأرقام", nav: "مراجعة الأرقام") else {
            return XCTFail("«مراجعة الأرقام» مافتحتش من المزيد")
        }
        // «إعادة الفحص» زرار في شريط الشاشة (`AuditView.swift:84-98`)، مش `Text`.
        door5Record(app, .button, "إعادة الفحص", file: "AuditView.swift", line: 90)
        door5Record(app, .text, "الفحوص السبعة", file: "AuditView.swift", line: 103)
        door5Finish("مراجعة الأرقام")
    }

    func testTheReferencesScreenRecordsItsGroupingAndTitle() {
        let app = door5DemoOwner()
        guard openMore(app, id: "more.references", title: "المراجع", nav: "المراجع") else {
            return XCTFail("«المراجع» مافتحتش من المزيد")
        }
        // عنوان شاشة «المراجع» بيوصل كـidentifier مش كـlabel (نفس سبب `.navid` في `Door5SweepSupport.swift:53-55`).
        door5Record(app, .navid, "المراجع", file: "AuditView.swift", line: 342)
        // «جمّعها بالقسم» لابل `Toggle` (`AuditView.swift:294`)، فالعنصر مش `staticText`.
        door5Record(app, .any, "جمّعها بالقسم", file: "AuditView.swift", line: 294)
        door5Record(app, .text, "التجميع بالقسم بس — مفيش تجميع بالشخص ولا باليوم.", file: "AuditView.swift", line: 298)
        door5Finish("المراجع")
    }
}

/// قفل الشهر — `more.monthclose`.
/// MonthCloseView.swift:173 «الحالة» + القيمتين · :174 «خطوات خلصت» والعدّاد.
///
/// **مش مسجّلين هنا**: :173 «كل الخطوات خلصت.» بيظهر بس لما كل الخطوات تخلص (الديمو فيه
/// خطوات ناقصة)، و:174 «N من M» نصه كله متغيّر مفيهوش ثابت يتسأل عليه.
final class Door5GapMonthCloseUITests: XCTestCase {

    func testTheMonthCloseCardRecordsItsStatusLines() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.monthclose", title: "قفل الشهر") } catch {
            return XCTFail("«قفل الشهر» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["قفل الشهر"].waitForExistence(timeout: 40), "قفل الشهر مافتحش")

        door5Record(app, .text, "الحالة", file: "MonthCloseView.swift", line: 173)
        door5Record(app, .text, "لسه في خطوات ناقصة.", file: "MonthCloseView.swift", line: 173)
        door5Finish("قفل الشهر")
    }
}

/// الموردين والعهد — `more.suppliers`. زرار الإضافة ليه `accessibilityLabel("مورد جديد")`.
/// SuppliersView.swift:481.
final class Door5GapSuppliersUITests: XCTestCase {

    func testTheAddSupplierButtonRecordsItsLabel() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.suppliers", title: "الموردين والعهد") } catch {
            return XCTFail("«الموردين والعهد» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["الموردين والعهد"].waitForExistence(timeout: 40),
                      "الموردين والعهد مافتحش")
        door5Record(app, .button, "مورد جديد", file: "SuppliersView.swift", line: 481)
        door5Finish("الموردين والعهد")
    }
}

/// السلة — الشاشة بقت متاحة بـ`SUFRA_DEMO_TRASH=1` (نفس اللي في `Door5TrashStateUITests`)،
/// وعنوانها هنا: TrashView.swift:161 «السلة».
final class Door5GapTrashTitleUITests: XCTestCase {

    func testTheTrashScreenRecordsItsTitle() {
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
        guard more.waitForExistence(timeout: 40) else { return XCTFail("منيو أدوات المخزون مش ظاهر") }
        more.tap()
        let bin = app.buttons["السلة"]
        guard bin.waitForExistence(timeout: 20) else { return XCTFail("«السلة» مش في منيو المخزون") }
        bin.tap()
        guard app.navigationBars["السلة"].waitForExistence(timeout: 40) else {
            return XCTFail("شاشة «السلة» مافتحتش")
        }
        door5Record(app, .nav, "السلة", file: "TrashView.swift", line: 161)
        door5Finish("السلة")
    }
}
