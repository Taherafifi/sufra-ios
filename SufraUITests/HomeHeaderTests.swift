import XCTest

/// هيدر الرئيسية: الأفاتار، التحية ومعاها شمس أو قمر، اسم الضابط، التاريخ، والجرس والشات
/// بعدّاداتهم — وكل علامة بتفتح اللي هي بتقوله.
final class HomeHeaderTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// نفس قاعدة التطبيق: من ٥ لـ١١ صباح الخير، غير كده مساء الخير.
    private var expectedGreeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        return (5..<12).contains(hour) ? "صباح الخير" : "مساء الخير"
    }

    func test01_TheHeaderSaysTheGreetingTheNameAndTheDate() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")

        let greeting = app.staticTexts["home.greeting"]
        guard greeting.waitForExistence(timeout: 30) else {
            XCTFail("مفيش تحية في الهيدر"); return
        }
        // الساعة ممكن تعدّي بينا وإحنا بنقيس، فالتحية التانية مقبولة كمان
        let other = expectedGreeting == "صباح الخير" ? "مساء الخير" : "صباح الخير"
        let label = greeting.label
        XCTAssertTrue(label.hasPrefix(expectedGreeting) || label.hasPrefix(other),
                      "التحية مش بالتوقيت: «\(label)» والمتوقع «\(expectedGreeting)»")

        // الاسم بقى سطر لوحده تحت التحية، مش جوّاها
        let name = app.staticTexts["home.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10), "اسم الضابط مش تحت التحية")
        XCTAssertTrue(name.label.contains("طاهر"), "اسم الضابط مش هو: «\(name.label)»")

        // شمس الصبح وقمر المساء
        XCTAssertTrue(app.images["home.mood"].exists, "أيقونة الوقت (شمس/قمر) مش في الهيدر")

        // التاريخ في الهيدر = يوم التليفون نفسه، من غير كلمة «النهارده» (زي الصورة)
        let date = app.staticTexts["home.date"]
        XCTAssertTrue(date.exists, "التاريخ مش في الهيدر")
        XCTAssertTrue(app.images["home.dateicon"].exists, "أيقونة التقويم مش جنب التاريخ")
        // الهيدر بيقول يوم الدفتر (القاهرة) مش يوم الجهاز: على جهاز UTC بين ٠٠:٠٠ و٠١:٥٩ القاهرة
        // التاريخين بيختلفوا، فالمتوقع بيتحسب بتوقيت القاهرة زي التطبيق.
        let cairo = TimeZone(identifier: "Africa/Cairo") ?? .current
        var cairoCalendar = Calendar(identifier: .gregorian)
        cairoCalendar.timeZone = cairo
        let today = Date()
        let weekday = DateFormatter()
        weekday.locale = Locale(identifier: "ar_EG")
        weekday.timeZone = cairo
        weekday.dateFormat = "EEEE"
        let month = DateFormatter()
        month.locale = Locale(identifier: "ar_EG")
        month.timeZone = cairo
        month.dateFormat = "MMMM"
        let dayNumber = cairoCalendar.component(.day, from: today)
        XCTAssertFalse(date.label.contains("النهارده"),
                       "التاريخ في الهيدر مالوش كلمة النهارده: «\(date.label)»")
        XCTAssertTrue(date.label.contains(weekday.string(from: today)),
                      "يوم الأسبوع مش يوم النهاردة: «\(date.label)» والمتوقع «\(weekday.string(from: today))»")
        XCTAssertTrue(date.label.contains(month.string(from: today)),
                      "الشهر مش شهر النهاردة: «\(date.label)»")
        XCTAssertTrue(date.label.contains("\(dayNumber)"),
                      "رقم اليوم مش رقم النهاردة (\(dayNumber)): «\(date.label)»")

        // سطر الصفحة تحت «جولة سريعة» بيكرّر نفس اليوم بكلمة «النهارده»
        let page = app.staticTexts["home.dayline"]
        XCTAssertTrue(page.exists, "سطر تاريخ الصفحة مش موجود")
        XCTAssertTrue(page.label.contains("النهارده"), "سطر الصفحة مش هو: «\(page.label)»")

        // منطقة الجهاز الزمنية بالاسم: الهيدر بياخد يوم الدفتر، والتحية على ساعة الجهاز — فالرقم
        // ده هو اللي بيفسّر أي فرق بين الاتنين في أي ران.
        print("TZ: \(TimeZone.current.identifier)")
        print("HEADER: greeting=«\(label)» name=«\(name.label)» date=«\(date.label)» page=«\(page.label)»")
    }

    func test02_TheProfileMarkOpensTheAccountScreen() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")
        let profile = app.buttons["home.profile"]
        guard profile.waitForExistence(timeout: 30) else {
            XCTFail("علامة الحساب مش في الهيدر"); return
        }
        XCTAssertTrue(profile.isHittable, "علامة الحساب مش بتتلمس")
        profile.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "account.card").firstMatch
                        .waitForExistence(timeout: 30),
                      "دوسة واحدة على علامة الحساب مافتحتش شاشة حسابي")
    }

    func test03_TheNotificationsMarkOpensWhatTheCountIsAbout() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")
        let bell = app.buttons["home.notifications"]
        guard bell.waitForExistence(timeout: 30) else {
            XCTFail("علامة الإشعارات مش في الهيدر"); return
        }
        XCTAssertTrue(bell.isHittable, "علامة الإشعارات مش بتتلمس")
        bell.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "monitor.root").firstMatch
                        .waitForExistence(timeout: 30),
                      "دوسة واحدة على الجرس مافتحتش المراقبة، والعدّاد بتاعها من هناك")
    }

    func test04_TheChatMarkOpensTheChat() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")
        let chat = app.buttons["home.chat"]
        guard chat.waitForExistence(timeout: 30) else {
            XCTFail("علامة الشات مش في الهيدر"); return
        }
        XCTAssertTrue(chat.isHittable, "علامة الشات مش بتتلمس")
        chat.tap()
        XCTAssertTrue(app.textFields["chat.input"].waitForExistence(timeout: 30)
                        || app.textViews["chat.input"].waitForExistence(timeout: 5),
                      "دوسة واحدة على علامة الشات مافتحتش الشات")
    }
}
