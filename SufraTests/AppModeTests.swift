import XCTest
@testable import Sufra

/// طريقة العرض: the simple layout keeps six destinations and hides the rest, and the choice is the
/// phone's own — it must never reach the battalion document.
final class AppModeTests: XCTestCase {

    private let kept = ["more.accounts", "more.collection", "more.settings"]
    private let hidden = ["more.officers", "more.handovers", "more.statements", "more.archive",
                          "more.log", "more.devicecheck", "more.monitor"]

    /// The simple layout keeps الحساب والتحصيل — the two that lost their tab — and الإعدادات, which
    /// is the only way back.
    func testTheSimpleLayoutKeepsThreeRowsAndHidesTheRest() {
        for id in kept {
            XCTAssertTrue(AppMode.showsMoreRow(id: id, simple: true), id)
        }
        for id in hidden {
            XCTAssertFalse(AppMode.showsMoreRow(id: id, simple: true), id)
        }
    }

    /// The full app hides nothing, including the three the simple one keeps.
    func testTheFullLayoutShowsEveryRow() {
        for id in kept + hidden {
            XCTAssertTrue(AppMode.showsMoreRow(id: id, simple: false), id)
        }
    }

    /// The line under the switch names the six destinations when the simple layout is on.
    func testTheSummaryNamesWhatIsOnScreen() {
        let simple = AppMode.summary(simple: true)
        for name in ["الرئيسية", "الوجبات", "المشتريات", "المزيد", "الحساب", "التحصيل"] {
            XCTAssertTrue(simple.contains(name), name)
        }
        XCTAssertTrue(AppMode.summary(simple: false).contains("كل الشاشات"))
    }

    /// The choice is kept on the phone and starts off, so a fresh install opens the full app.
    func testTheChoiceIsKeptAndStartsOff() throws {
        let suite = try XCTUnwrap(UserDefaults(suiteName: "sufra.appmode.tests"))
        suite.removePersistentDomain(forName: "sufra.appmode.tests")
        XCTAssertFalse(AppMode.simple(suite))

        AppMode.setSimple(true, suite)
        XCTAssertTrue(AppMode.simple(suite))
        XCTAssertTrue(AppMode.simple(suite), "reading it again gives the same answer")

        AppMode.setSimple(false, suite)
        XCTAssertFalse(AppMode.simple(suite))
        suite.removePersistentDomain(forName: "sufra.appmode.tests")
    }
}
