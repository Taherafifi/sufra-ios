import XCTest
@testable import Sufra

/// ١٤٧ — تاب المخزون بيتشال والاختيار عليه.
///
/// السيناريو (اتكتب قبل الكود): وأنت واقف على تاب المخزون، فعّل الوضع المبسّط → التطبيق يوديك
/// الرئيسية. العيب: `managerTabs` بيشيل التاب من الشريط، و`router.tab` بيفضل على تاب مش موجود.
final class P6TabChoiceTests: XCTestCase {

    func testHidingTheTabHeIsStandingOnMovesHimHome() {
        XCTAssertEqual(TabChoice.afterHiding(.stock, from: .stock), .home)
    }

    func testHidingAnotherTabLeavesHisSelectionAlone() {
        for tab in [RootTab.home, .purchases, .meals, .more] {
            XCTAssertEqual(TabChoice.afterHiding(.stock, from: tab), tab,
                           "شيل تاب مش واقف عليه مايغيّرش اللي هو فيه")
        }
    }
}
