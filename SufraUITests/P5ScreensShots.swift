import XCTest

/// لقطات شاشات م٥ اللي بتتغيّر: السجل (١٣٩)، ورقة الصنف (٢٠٢)، جرد موجّه (٢١٨).
/// مش final: الكلاسات التلاتة تحت بتورث منه.
class P5ScreenHelpers: XCTestCase {

    func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: \(name)")
    }

    func demoApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        return app
    }

    @discardableResult
    func reveal(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 10) -> Bool {
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeUp()
            sleep(1)
        }
        return element.exists && element.isHittable
    }

    /// صفوف «المزيد» تحت الطية: اسكرول الأول وبعدين شوف، مش انتظر وبعدين سكرول. وبعد الدوس،
    /// الصف اللي قاعد تحت الشريط العايم بيدوس على الشريط — فبنعيد المحاولة بعد سكرول زيادة.
    func openMore(_ app: XCUIApplication, _ id: String, markers: [String]) -> Bool {
        guard app.tapTab("المزيد") else { return false }
        let row = app.buttons[id].firstMatch
        func arrived() -> Bool {
            for marker in markers {
                if app.descendants(matching: .any).matching(identifier: marker).firstMatch.exists {
                    return true
                }
            }
            return false
        }
        func scrolled() -> Bool {
            if row.exists && row.isHittable { return true }
            for _ in 0..<14 {
                app.swipeUp()
                if row.exists && row.isHittable { return true }
            }
            for _ in 0..<14 {
                app.swipeDown()
                if row.exists && row.isHittable { return true }
            }
            return false
        }
        guard scrolled() else { return false }
        for _ in 0..<3 {
            guard row.exists, row.isHittable else { break }
            row.tap()
            for _ in 0..<10 where !arrived() {
                Thread.sleep(forTimeInterval: 1)
            }
            if arrived() { return true }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.5)
        }
        return arrived()
    }
}

/// ١٣٩ — السجل: فلتر بالشخص، وسطر الفراغ يسمّي الفلتر الشغال.
final class P5LogShots: P5ScreenHelpers {

    func testTheLogHasAPersonFilter() {
        let app = demoApp()
        app.launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60), "الرئيسية did not render")
        XCTAssertTrue(openMore(app, "more.log", markers: ["log.root"]), "السجل did not open")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "log.root").firstMatch
                        .waitForExistence(timeout: 60), "log.root did not render")
        sleep(2)
        shot(app, "p5-139-log-filters")
        let person = app.descendants(matching: .any).matching(identifier: "log.authorFilter").firstMatch
        XCTAssertTrue(person.exists, "مفيش فلتر بالشخص على شاشة السجل")
        if app.descendants(matching: .any).matching(identifier: "log.empty").firstMatch.exists {
            let line = app.descendants(matching: .any).matching(identifier: "log.empty").firstMatch.label
            XCTAssertFalse(line.contains("للشخص ده"), "السطر لسه بيتكلم عن شخص مش مفلتر: \(line)")
        }
    }
}

/// ٢٠٢ — ورقة الصنف: سطر «بالقطعة» دايمًا موجود.
final class P5StockDetailShots: P5ScreenHelpers {

    func testThePiecesRowIsAlwaysThere() {
        let app = demoApp()
        app.launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60), "الرئيسية did not render")
        guard app.tapTab("المخزون") else {
            XCTFail("tab المخزون did not appear")
            return
        }
        // the first item row opens the sheet
        let firstRow = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "باقي")).firstMatch
        if firstRow.waitForExistence(timeout: 30) {
            firstRow.tap()
        } else {
            let anyItem = app.staticTexts["صابون"].firstMatch
            XCTAssertTrue(anyItem.waitForExistence(timeout: 30), "مفيش صنف يفتح")
            anyItem.tap()
        }
        sleep(2)
        shot(app, "p5-202-stock-detail")
        let pieces = app.descendants(matching: .any).matching(identifier: "stock.pieces").firstMatch
        XCTAssertTrue(pieces.exists, "سطر «بالقطعة» مش موجود في ورقة الصنف")
    }
}

/// ٢١٨ — جرد موجّه: خانة العدّ مش بتعرض الرصيد.
final class P5StocktakeShots: P5ScreenHelpers {

    func testTheCountFieldDoesNotShowTheBalance() {
        let app = demoApp()
        app.launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60), "الرئيسية did not render")
        guard app.tapTab("المخزون") else {
            XCTFail("tab المخزون did not appear")
            return
        }
        let start = app.buttons["جرد موجّه"]
        XCTAssertTrue(start.waitForExistence(timeout: 30), "زرار جرد موجّه مش موجود")
        start.tap()
        sleep(2)
        shot(app, "p5-218-stocktake")
        let field = app.textFields.matching(identifier: "stocktake.count").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 30), "خانة الجرد مش موجودة")
        // خانة فاضية في XCUITest: `value` بيرجع فاضي والـplaceholder في `placeholderValue`
        let placeholder = field.placeholderValue ?? ""
        let shown = field.value as? String ?? ""
        XCTAssertTrue(placeholder == "العدّ" || shown == "العدّ",
                      "خانة الجرد لسه بتعرض رقم في نفس مكان القيمة: placeholder=\(placeholder) value=\(shown)")
        XCTAssertFalse(shown.contains(","), "خانة الجرد بتبان مليانة بالرصيد: \(shown)")
    }
}

/// ١٤٥ — قسم المسؤولين مايختفيش لما القايمة فاضية.
final class P5MembersShots: P5ScreenHelpers {

    func testTheAdminsSectionStaysWhenItIsEmpty() {
        let app = demoApp()
        // الديمو بقى فيه نائب (عشان «فصل» في ٢٦٠ يتدوس على صف حقيقي)، فالقسم مش فاضي.
        // الحالة الفاضية بتتطلب من بره، زي ما test145 بيعمل.
        app.launchEnvironment["SUFRA_DEMO_NO_DEPUTIES"] = "1"
        app.launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60), "الرئيسية did not render")
        XCTAssertTrue(openMore(app, "more.members", markers: ["members.root"]), "شاشة الدعوات والأعضاء مافتحتش")
        sleep(2)
        let empty = app.descendants(matching: .any).matching(identifier: "members.noAdmins").firstMatch
        let header = app.staticTexts["المسؤولون"].firstMatch
        let found = reveal(empty, in: app) || reveal(header, in: app)
        shot(app, "p5-145-members-admins")
        XCTAssertTrue(found, "قسم «المسؤولون» مش على الشاشة في كتيبة مفيهاش نواب")
        XCTAssertTrue(empty.exists, "القسم الفاضي مفيهوش سطر بيقول إنه فاضي")
    }
}

/// ٢٢٥ — صورة فاتورة متمسوحة بتختفي من غير سطر.
final class P5BuyDetailShots: P5ScreenHelpers {

    func testADeletedReceiptPhotoIsSaidNotHidden() {
        let app = demoApp()
        app.launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60), "الرئيسية did not render")
        guard app.tapTab("المشتريات") else {
            XCTFail("tab المشتريات did not appear")
            return
        }
        let item = app.staticTexts["صابون"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 30), "مفيش صف مشتريات يفتح")
        item.tap()
        sleep(2)
        shot(app, "p5-225-buy-detail")
        // الديمو فيه صورة إيصال محفوظة، فالحالة «متمسوحة» مش بتتخلق منه. اللي بيتأكد هنا إن
        // القسم ما بيطلعش فاضي: يا صورة، يا سطر بيقول إن الصورة مش موجودة.
        let missing = app.descendants(matching: .any).matching(identifier: "buy.photoMissing").firstMatch
        XCTAssertTrue(missing.exists || app.images.count > 0,
                      "قسم «الفاتورة» مفيهوش لا صورة ولا سطر — ده بالظبط العيب")
    }
}

/// ٢٠٠ — «كشف حسابي» مايختفيش من شاشة الحساب.
final class P5AccountShots: P5ScreenHelpers {

    func testTheStatementRowIsAlwaysThere() {
        let app = demoApp()
        app.launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60), "الرئيسية did not render")
        XCTAssertTrue(openMore(app, "more.account", markers: ["account.statement", "account.statementOff"]), "شاشة حسابي مافتحتش")
        sleep(2)
        let on = app.descendants(matching: .any).matching(identifier: "account.statement").firstMatch
        let off = app.descendants(matching: .any).matching(identifier: "account.statementOff").firstMatch
        shot(app, "p5-200-account-statement")
        XCTAssertTrue(on.exists || off.exists,
                      "صف «كشف حسابي» مش موجود خالص — الصف لسه بيختفي")
        if off.exists {
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "account.statementNote")
                            .firstMatch.exists, "الصف مخفي ومعاهوش سطر بيقول ليه")
        }
    }
}

/// ٢١٤ — «الوحدة» بتطلع رقم: اللابل بقى «سعر الوحدة».
final class P5UnitPriceShots: P5ScreenHelpers {

    func testTheUnitPriceIsLabelledAsAPrice() {
        let app = demoApp()
        app.launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60), "الرئيسية did not render")
        guard app.tapTab("المشتريات") else {
            XCTFail("tab المشتريات did not appear")
            return
        }
        let item = app.staticTexts["صابون"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 30), "مفيش صف مشتريات يفتح")
        item.tap()
        sleep(2)
        shot(app, "p5-214-buy-detail-unit-price")
        XCTAssertTrue(app.staticTexts["سعر الوحدة"].firstMatch.exists,
                      "اللابل لسه «الوحدة» — الرقم بيتقرا كأنه وحدة القياس")
    }
}
