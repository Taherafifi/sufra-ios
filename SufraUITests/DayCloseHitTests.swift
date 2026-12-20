import XCTest

/// Measures who takes a tap on the تقفيل اليوم tile at the bottom of الرئيسية.
///
/// Nothing in the app changes here: this only taps three exact points and writes down what is under
/// each one, which element is hittable there, where the floating bar sits, and whether the screen
/// opened. Item 262 says the tile only opens after a scroll (run #46); the code path looks correct,
/// so the cause has to be measured before anything is changed.
final class DayCloseHitTests: XCTestCase {

    override func setUpWithError() throws { continueAfterFailure = true }

    private func demoApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        return app
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: " + name)
    }

    /// Everything in the accessibility tree whose frame holds the point, deepest last: the last one
    /// listed is the element the touch lands on as far as XCUITest can see (it has no public
    /// hitTest, so the tree plus the hittable flags is the closest reading there is).
    private func under(_ app: XCUIApplication, _ point: CGPoint) {
        let all = app.descendants(matching: .any).allElementsBoundByIndex
        var found: [(CGFloat, XCUIElement)] = []
        for e in all {
            let f = e.frame
            if f.width > 0, f.height > 0, f.contains(point) {
                found.append((f.width * f.height, e))
            }
        }
        found.sort { $0.0 < $1.0 }
        for (area, e) in found {
            let id = e.identifier.isEmpty ? "—" : e.identifier
            print("UNDER type=\(e.elementType.rawValue) id=\(id) label=«\(e.label)» hittable=\(e.isHittable) area=\(Int(area)) frame=\(e.frame)")
        }
        if found.isEmpty { print("UNDER nothing in the tree holds this point") }
    }

    func test01_WhoTakesTheTapAtTheDayCloseTile() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }

        let tile = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        let label = app.staticTexts["تقفيل اليوم"].firstMatch
        let root = app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
        print("MEASURE tile exists=\(tile.exists) hittable=\(tile.isHittable) frame=\(tile.frame)")
        print("MEASURE label exists=\(label.exists) hittable=\(label.isHittable) frame=\(label.frame)")

        // the floating bar: its five tabs are the only elements it publishes
        var barTop = CGFloat.greatestFiniteMagnitude
        var barBottom = CGFloat.zero
        for id in ["tab.الرئيسية", "tab.المشتريات", "tab.الوجبات", "tab.المخزون", "tab.المزيد"] {
            let b = app.buttons[id].firstMatch
            if b.exists {
                let f = b.frame
                barTop = min(barTop, f.minY)
                barBottom = max(barBottom, f.maxY)
                print("MEASURE bar tab \(id) hittable=\(b.isHittable) frame=\(f)")
            } else {
                print("MEASURE bar tab \(id) is not in the tree")
            }
        }
        print("MEASURE bar box from its tabs: top=\(barTop) bottom=\(barBottom)")
        print("MEASURE window frame=\(app.windows.firstMatch.frame)")

        let tf = tile.frame
        let lf = label.frame
        let points: [(String, CGPoint)] = [
            ("tile-centre", CGPoint(x: tf.midX, y: tf.midY)),
            ("label-centre", CGPoint(x: lf.midX, y: lf.midY)),
            ("tile-top+5", CGPoint(x: tf.midX, y: tf.minY + 5))
        ]

        for (name, point) in points {
            print("MEASURE point \(name) at \(point)")
            under(app, point)
            let coord = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: point.x, dy: point.y))
            coord.tap()
            let opened = root.waitForExistence(timeout: 8)
            let bars = app.navigationBars.allElementsBoundByIndex.map { $0.identifier }
            print("MEASURE tap \(name) opened=\(opened) navbars=\(bars)")
            snap(app, "hit-" + name)
            if opened {
                if app.navigationBars.buttons.element(boundBy: 0).exists {
                    app.navigationBars.buttons.element(boundBy: 0).tap()
                    Thread.sleep(forTimeInterval: 1.5)
                }
            }
        }

        // a sweep down the tile, five points at a time: the first run showed the label's line dead
        // while the tile's top band opened, so the whole height is walked to find the exact band
        let top = tf.minY
        var y = top + 3
        while y < tf.maxY {
            let point = CGPoint(x: tf.midX, y: y)
            let coord = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: point.x, dy: point.y))
            coord.tap()
            let opened = root.waitForExistence(timeout: 6)
            print("MEASURE sweep y=\(y) opened=\(opened)")
            if opened, app.navigationBars.buttons.element(boundBy: 0).exists {
                app.navigationBars.buttons.element(boundBy: 0)
                    .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                Thread.sleep(forTimeInterval: 1.2)
            }
            y += 5
        }

        // the tree around the tile, so the log carries what sits over it
        print("MEASURE ---- tree lines that matter ----")
        for line in app.debugDescription.split(separator: "\n") {
            let s = String(line)
            if s.contains("home.dayclose") || s.contains("تقفيل اليوم") || s.contains("tab.") {
                print("TREE " + s.trimmingCharacters(in: .whitespaces))
            }
        }
    }

    /// الحارس (#s0lk57): تايل «تقفيل اليوم» بعيد عن الشريط العايم بمسافة الإيد مش العين، وبيعمل اللي
    /// مكتوب عليه بدوسة واحدة، وتاب الرئيسية لما بيتداس تاني وهو مفتوح بيرجّع الاستاك لأوله.
    func test02_TheDayCloseTileClearsTheBarAndTheOpenTabReturnsToRoot() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }

        let tile = app.buttons["home.dayclose"].firstMatch
        guard tile.waitForExistence(timeout: 30) else {
            XCTFail("«تقفيل اليوم» مش على الرئيسية"); return
        }
        // المسافة المطلوبة محسوبة من الهامش اللي الشاشات بتستخدمه: Layout.tabBarClearance = ١٥٠،
        // والحد الأدنى ١٤٠ (١٥٠ − ١٠). الرقم مكتوب هنا لأن تست الـUI مش بيشوف كود التطبيق،
        // فلو Layout.tabBarClearance اتغيّر لازم يتغيّر معاه.
        let clearance: CGFloat = 150
        let need = clearance - 10

        let window = app.windows.firstMatch.frame
        let clear = window.maxY - tile.frame.maxY
        let barTop = app.buttons["tab.الرئيسية"].firstMatch.frame.minY
        let line = "tile frame=\(tile.frame) window=\(window) clear=\(clear) hittable=\(tile.isHittable) barTop=\(barTop)"
        print("HITGUARD " + line)

        // التايل مش آخر صف في الرئيسية (بعده قسم الفترة وسطر التراجع)، فمسافة الهامش بتتقاس على
        // آخر صف فعلي بعد السحب لتحت. اللي بيتقاس على التايل نفسه حاجتين: إنه مابيتداخلش مع
        // الشريط، وإنه بيتلمس من غير سكرول.
        XCTAssertLessThanOrEqual(tile.frame.maxY, barTop, "التايل بيدخل جوه الشريط العايم: " + line)
        XCTAssertTrue(tile.isHittable, "التايل ظاهر ومش بيتلمس من غير سكرول: " + line)

        for _ in 0..<4 { app.swipeUp() }
        Thread.sleep(forTimeInterval: 0.6)
        let undoRow = app.descendants(matching: .any).matching(identifier: "home.undo").firstMatch
        let lastRow = undoRow.exists
            ? undoRow
            : app.descendants(matching: .any).matching(identifier: "home.pricehistory").firstMatch
        let lastClear = window.maxY - lastRow.frame.maxY
        let tail = "last=\(lastRow.identifier) frame=\(lastRow.frame) window=\(window) clear=\(lastClear) need=\(need)"
        print("HITGUARD-TAIL " + tail)
        XCTAssertGreaterThanOrEqual(lastClear, need,
                                    "آخر صف في الرئيسية لسه جوه مساحة الشريط العايم: " + tail)

        // رجوع لأول القايمة قبل الدوس: التايل لازم يتفتح بدوسة واحدة من غير سكرول
        for _ in 0..<4 { app.swipeDown() }
        Thread.sleep(forTimeInterval: 0.6)
        tile.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
                        .waitForExistence(timeout: 20),
                      "دوسة واحدة على التايل مافتحتش «تقفيل اليوم»: " + line)

        // التاب اللي هو واقف عليه بيتداس تاني: الشاشة اللي جواه بترجع لأولها
        let homeTab = app.buttons["tab.الرئيسية"].firstMatch
        XCTAssertTrue(homeTab.waitForExistence(timeout: 10), "تاب الرئيسية مش في الشريط")
        homeTab.tap()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 20),
                      "الدوس على تاب الرئيسية وهو مفتوح مارجّعش للجذر")
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "day.root").firstMatch.exists,
                       "شاشة تقفيل اليوم فضلت مفتوحة بعد الدوس على التاب")
    }
}
