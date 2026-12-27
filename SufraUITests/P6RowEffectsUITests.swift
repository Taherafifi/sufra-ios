import XCTest

/// الأزرار اللي بتعمل حاجة — مش بس إنها موجودة.
///
/// كل حالة هنا بتدوس الزرار وبتشوف الأثر: الطلب اترفض؟ الكود اتلغى؟ الفرق اتوزّع؟ الزرار اللي
/// بيتداس ومابيعملش حاجة هو العيب اللي بنقفله، فتست بيقول «الزرار موجود» مش إثبات.
final class P6RowEffectsUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch() throws -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode")
            return app
        }
        return app
    }

    func testRejectingARequestTakesItOutOfThePendingList() throws {
        let app = try launch()
        guard app.tapTab("المزيد") else { XCTFail("المزيد tab never appeared"); return }
        try app.openMoreRow("more.payrequests", title: "طلبات السداد")

        let reject = app.buttons["payreq.reject"].firstMatch
        guard reject.waitForExistence(timeout: 30) else {
            // الديمو فيه طلب مستني (`DemoData.paymentRequests` رقم 9001)، والشاشة مالهاش شرط دور،
            // و`.task` بينادي `load()`. فظهور قايمة فاضية هنا **عيب**، مش سبب للتخطي.
            let seen = app.staticTexts.allElementsBoundByIndex.prefix(12).map(\.label)
                .joined(separator: " | ")
            XCTFail("طلب السداد المستني مش على الشاشة. اللي ظاهر: «\(seen)»")
            return
        }
        let before = app.buttons.matching(identifier: "payreq.reject").count
        reject.tap()

        let confirm = app.alerts.buttons["رفض الطلب"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "«رفض الطلب» ماسألش الأول")
        confirm.tap()

        // الأثر الحقيقي: الطلب بيظهر في «آخر القرارات» بحالة «مرفوض». عدد الأزرار بيقلّ لو
        // الشاشة عملت refresh، فمش دليل على كتابة.
        let rejected = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "مرفوض")).firstMatch
        XCTAssertTrue(rejected.waitForExistence(timeout: 30),
                      "«رفض» اتداس والطلب ماظهرش كمرفوض في آخر القرارات")
        XCTAssertEqual(app.buttons.matching(identifier: "payreq.reject").count, before - 1,
                       "الطلب اترفض بس لسه في قايمة المستني")
    }

    func testRevokingAnInviteTakesTheCodeAway() throws {
        let app = try launch()
        guard app.tapTab("المزيد") else { XCTFail("المزيد tab never appeared"); return }
        try app.openMoreRow("more.members", title: "الدعوات والأعضاء")

        let revoke = app.buttons["members.revoke"].firstMatch
        guard revoke.waitForExistence(timeout: 30) else {
            throw XCTSkip("مفيش دعوة شغالة في الديمو تلغيها")
        }
        let before = app.buttons.matching(identifier: "members.revoke").count
        revoke.tap()
        // الإلغاء بيسأل الأول («إلغاء الدعوة؟»): الدوسة لوحدها بتفتح التنبيه ومابتلغيش حاجة،
        // والتست كان بيستنى العدّ ينقص من غير ما يدوس التأكيد.
        let confirm = app.alerts.buttons["إلغاء الدعوة"]
        if confirm.waitForExistence(timeout: 10) { confirm.tap() }

        let fewer = expectation(for: NSPredicate(format: "count == %d", before - 1),
                                evaluatedWith: app.buttons.matching(identifier: "members.revoke"))
        wait(for: [fewer], timeout: 30)
        XCTAssertEqual(app.buttons.matching(identifier: "members.revoke").count, before - 1,
                       "«إلغاء» اتداس والكود فضل شغال")
    }

    func testSpreadingTheGapChangesTheFigure() throws {
        let app = try launch()
        let tile = app.buttons["home.dayclose"]
        guard tile.waitForExistence(timeout: 20) else {
            XCTFail("«تقفيل اليوم» مش على الرئيسية"); return
        }
        tile.tap()

        // الديمو بيفتح بعدّ مطابق للدفتر، فمفيش فرق يتوزّع. التست بيعمل الفرق بنفسه: بيكتب
        // عدّ أقل من الدرج، والفرق بيظهر قبل التقفيل — وبعدها «وزّع بالتساوي» بيبقى ليه معنى.
        // خانة العدّ تحت الشاشة بعدة مرات تمرير (`closeSection` آخر الليست)، وList في SwiftUI
        // ما بتعملش صفوف برّه الشاشة — فالعنصر مش موجود في الشجرة قبل التمرير.
        let count = app.textFields["day.count"]
        for _ in 0..<8 where !(count.exists && count.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(count.waitForExistence(timeout: 20), "خانة العدّ مش على شاشة التقفيل")
        count.tap()
        count.typeText("1")
        if app.buttons["day.countDone"].waitForExistence(timeout: 5) {
            app.buttons["day.countDone"].tap()
        }

        let split = app.buttons["day.splitEven"]
        guard split.waitForExistence(timeout: 20) else {
            XCTFail("عدّ 1 جنيه والدرج فيه فلوس: الفرق المفروض يظهر و«وزّع بالتساوي» معاه"); return
        }
        // اللي «وزّع بالتساوي» بيغيّره هو سطر «الباقي … جنيه» جوّه بلوك التوزيع
        // (`day.allocRemaining`) — مش فرق الميزان (`day.gap`): الديمو متوازن، ففرق الميزان
        // ما بيظهرش أصلًا، وكان التست بيستنى عنصر مش موجود.
        // بلوك العجز بقى **مختصر** لحد ما حد يدوس: السطر والزرارين بس، وصفوف الضباط وسطر الباقي
        // بيظهروا بعد الدوسة (بند #459 — البلوك الكامل كان بيزق كارت «عدّ الخزنة» تحت الكيبورد).
        // فالترتيب هنا: دوسة الأول، وبعدها السطر يظهر ويبقى ليه لابل حقيقي.
        let remaining = app.staticTexts["day.allocRemaining"].firstMatch
        split.tap()
        XCTAssertTrue(remaining.waitForExistence(timeout: 20), "سطر الباقي مش في بلوك التوزيع")
        XCTAssertFalse(remaining.label.isEmpty, "سطر الباقي ظهر فاضي بعد «وزّع بالتساوي»")
        // كارت «الأصول والمصادر متساويين» معرّفه على حاوية، ونوعه في الشجرة مش مضمون —
        // بنسأل بالمعرّف على أي نوع بدل `otherElements` (اللي كان بيرجع صفر).
        let balanced = app.descendants(matching: .any).matching(identifier: "day.balanced").firstMatch
        // الكارت ده فوق شاشة التقفيل (balanceSection قبل closeSection)، والتست وصّل لحد خانة العدّ
        // تحت خالص — فالكارت برّه الشاشة وList مابتبنيهوش غير وهو قريب.
        //
        // **`app.swipeDown()`/`swipeUp()` مابيحرّكوش الشاشة دي.** السحبة على التطبيق بتبدأ عند
        // ٧٥٪ من ارتفاع النافذة، والفوتر الثابت (`safeAreaInset` في DailyCloseView) واقف هناك:
        // السحبة بتقع عليه والقايمة واقفة — ران #508: ٨ سحبات متبادلة والكارت ماظهرش ولا مرة.
        // بنسحب بنقطة محددة فوق الفوتر (٢٠٪ → ٤٥٪ للرجوع لفوق، والعكس للنزول).
        func dragPage(towardTop: Bool) {
            let from = CGVector(dx: 0.5, dy: towardTop ? 0.20 : 0.45)
            let to = CGVector(dx: 0.5, dy: towardTop ? 0.45 : 0.20)
            app.coordinate(withNormalizedOffset: from)
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: to))
            Thread.sleep(forTimeInterval: 0.4)
        }
        for _ in 0..<6 where !balanced.exists { dragPage(towardTop: true) }
        for _ in 0..<3 where !balanced.exists { dragPage(towardTop: false) }
        let gapCard = app.descendants(matching: .any).matching(identifier: "day.gap").firstMatch
        if !balanced.exists {
            // الدليل في الرسالة نفسها: القايمة اتحركت ولا لأ، وأنهي معرّفات `day.` في الشجرة.
            let list = app.collectionViews.firstMatch
            let ids = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "day."))
                .allElementsBoundByIndex.prefix(20).map(\.identifier)
                .joined(separator: ",")
            let seen = app.staticTexts.allElementsBoundByIndex.prefix(10).map(\.label)
                .joined(separator: " | ")
            print("P6-GAP-DUMP list=\(list.exists ? "\(list.frame)" : "none") dayIds=«\(ids)» "
                  + "gap=\(gapCard.exists) texts=«\(seen)»")
        }
        XCTAssertTrue(balanced.waitForExistence(timeout: 15),
                      "الفرق اتوزّع على الشاشة بس الشاشة لسه مش متوازنة — الباقي: «\(remaining.label)» "
                      + "· كارت الفرق (day.gap) \(gapCard.exists ? "ظاهر" : "مش ظاهر")")
    }
}
