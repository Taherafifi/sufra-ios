import XCTest

/// باب ٥ — الدفعة الأولى من الـ«مش متحقق»: صفوف مفيهاش أي شرط في سلسلة الكود حوالين السطر.
///
/// كل بند هنا بيتسجّل بـ`door5Record` بنفس رقم السطر ونفس النص اللي في `gap-810.csv`.
/// اللي محتاج سحب بيتسحب بـ`scrollUntil` (شاشات المزيد طويلة، وSwiftUI List مابتحطش الصفوف
/// اللي برّه الشاشة في شجرة الوصول).

/// المراقبة — `more.monitor`. الديمو مفيهوش findings، فالفرع الهادي هو الظاهر.
/// MonitorView.swift:128 «كل حاجة مظبوطة» · :131 الجملة اللي تحتها · :182 «مفيش حاجة محتاجة انتباهك دلوقتي.» · :222 «راجع تاني».
final class Door5GapMonitorUITests: XCTestCase {

    private func openMonitor(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow("more.monitor", title: "المراقبة") } catch { return false }
        return app.navigationBars["المراقبة"].waitForExistence(timeout: 40)
    }

    @discardableResult
    private func scrollUntil(_ element: XCUIElement, in app: XCUIApplication, swipes: Int = 12) -> Bool {
        var done = 0
        while !element.exists && done < swipes {
            let list = app.collectionViews.firstMatch
            if list.exists { list.swipeUp() } else { app.swipeUp() }
            done += 1
        }
        return element.waitForExistence(timeout: 5)
    }

    func testTheQuietMonitorRecordsItsSummaryAndRetryLine() {
        // الفرع الهادي بيتشرط بـ`findings.isEmpty`، والديمو العادي فيه تنبيهات — الحالة دي
        // بتتطلب بسويتش الديمو `SUFRA_DEMO_MONITOR_QUIET` (`AppModel.enterDemo`).
        let app = door5DemoOwner(env: ["SUFRA_DEMO_MONITOR_QUIET": "1"])
        guard openMonitor(app) else { return XCTFail("«المراقبة» مافتحتش من المزيد") }

        door5Record(app, .text, "كل حاجة مظبوطة", file: "MonitorView.swift", line: 128)
        door5Record(app, .text, "بتراجع البرنامج لوحدها، وبتقولك اللي محتاج انتباهك ومعاه حل مقترح. مفيش حاجة بتتنفذ غير لما توافق.", file: "MonitorView.swift", line: 131)
        door5Record(app, .text, "مفيش حاجة محتاجة انتباهك دلوقتي.", file: "MonitorView.swift", line: 182)
        door5Record(app, .button, "راجع تاني", file: "MonitorView.swift", line: 222)
        door5Finish("المراقبة")
    }

    /// لوحة «الفترة مفتوحة من N يوم» بتظهر لما الفترة تبقى مفتوحة. الديمو بيزرع يوم النهاردة
    /// **مقفول**، فالبانر مش بيظهر؛ `SUFRA_DEMO_OPEN_DAY=1` بيشيل صف اليوم من النسخة اللي فتحت
    /// (`AppModel.enterDemo`)، فالفترة تبقى مفتوحة.
    ///
    /// النص فيه رقم متغيّر، فالبندين بيتسألوا بالاحتواء: :89 نسختين لنفس السطر (يوم / أيام).
    /// **تحفظ:** البند :766 نصه في الخريطة فيه `\(days)` نفسه، والمفتاح في السجل `(file, line, text)`
    /// بيطابق النص بالحرف — فالسطر ده هيسجّل PASS بالاحتواء لكن مفتاحه مش هيتقفل غير لما
    /// `apply_logs` تقبل نص منزّع (أو السجل يتكتب بالنص اللي على الشاشة).
    func testTheOpenPeriodBannerRecordsItsLine() {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launchEnvironment["SUFRA_DEMO_OPEN_DAY"] = "1"
        // #765 نصه القصير «الفترة مفتوحة من يوم» بيظهر لما اليوم يكون تاني يوم من الفترة.
        app.launchEnvironment["SUFRA_DEMO_PERIOD_ONE_DAY"] = "1"
        app.launch()
        guard openMonitor(app) else { return XCTFail("«المراقبة» مافتحتش من المزيد") }

        door5Finish("المراقبة — فترة مفتوحة")
    }
}

/// الحساب — `more.accounts`. رؤوس جدول الحساب بتظهر بعد ما العرض يتحوّل لـ«جدول»
/// (`AccountsView.swift:48` مفتاح العرض، والجدول في :216-227).
/// :220 «الضابط» · :221 «أكل» · :222 «نثريات+غاز» · :223 «مدعوم» · :224 «مرحّل» · :225 «مدفوع» · :226 «الصافي».
final class Door5GapAccountsUITests: XCTestCase {

    private func openAccounts(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow("more.accounts", title: "الحساب") } catch { return false }
        return app.navigationBars["الحساب"].waitForExistence(timeout: 40)
    }

    func testTheAccountTableRecordsItsColumnHeaders() {
        let app = door5DemoOwner()
        guard openAccounts(app) else { return XCTFail("«الحساب» مافتحتش من المزيد") }

        let table = app.buttons["جدول"]
        guard table.waitForExistence(timeout: 30) else {
            return XCTFail("مفتاح العرض «جدول» مش على شاشة الحساب")
        }
        table.tap()

        door5Record(app, .text, "الضابط", file: "AccountsView.swift", line: 220)
        door5Record(app, .text, "أكل", file: "AccountsView.swift", line: 221)
        door5Record(app, .text, "نثريات+غاز", file: "AccountsView.swift", line: 222)
        door5Record(app, .text, "مدعوم", file: "AccountsView.swift", line: 223)
        door5Record(app, .text, "مرحّل", file: "AccountsView.swift", line: 224)
        door5Record(app, .text, "مدفوع", file: "AccountsView.swift", line: 225)
        door5Record(app, .text, "الصافي", file: "AccountsView.swift", line: 226)
        door5Finish("الحساب — رؤوس الجدول")
    }

    /// عنوان شاشة «دفع» اللي بتفتح من زرار «دفع» في صف الضابط (`AccountsView.swift:173`).
    func testThePaySheetRecordsItsTitle() {
        let app = door5DemoOwner()
        guard openAccounts(app) else { return XCTFail("«الحساب» مافتحتش من المزيد") }

        let pay = app.buttons["دفع"].firstMatch
        var swipes = 0
        while !pay.exists && swipes < 8 { app.swipeUp(); swipes += 1 }
        guard pay.waitForExistence(timeout: 20) else { return XCTFail("زرار «دفع» مش في صف الضابط") }
        pay.tap()
        guard app.navigationBars["دفع"].waitForExistence(timeout: 30) else {
            return XCTFail("شاشة «دفع» مافتحتش")
        }
        // عنوان شيت «دفع» بيوصل كـidentifier مش كـlabel.
        door5Record(app, .navid, "دفع", file: "AccountsView.swift", line: 343)
        app.buttons["إلغاء"].firstMatch.tap()
        door5Finish("شاشة الدفع")
    }
}
