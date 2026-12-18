import XCTest
@testable import Sufra

/// ١٩٣ — الوضع المبسّط بيخفي الحساب والخروج.
///
/// السيناريو (اتكتب قبل الكود): فعّل الوضع المبسّط → «المزيد» فيه الحساب والتحصيل والإعدادات زي ما
/// هو، وفيه كمان «حسابي» اللي جوّاه الخروج. العيب: الوضع المبسّط كان فيه تلات صفوف بس، فمفيش أي
/// طريق للخروج من الحساب غير إنك ترجّع الوضع الكامل الأول.
final class P6SimpleLayoutTests: XCTestCase {

    func testTheSimpleLayoutKeepsTheAccountRow() {
        XCTAssertTrue(MoreSimpleRows.required.contains(.account),
                      "«حسابي» جوّاه الخروج، والوضع المبسّط ماينفعش يقفله")
    }

    func testTheSimpleLayoutKeepsItsOtherThreeRows() {
        XCTAssertTrue(MoreSimpleRows.required.contains(.accounts))
        XCTAssertTrue(MoreSimpleRows.required.contains(.collection))
        XCTAssertTrue(MoreSimpleRows.required.contains(.settings))
    }

    func testTheHiddenScreensStayHidden() {
        for route in [MoreRoute.officers, .members, .requests, .archive, .monthClose] {
            XCTAssertFalse(MoreSimpleRows.required.contains(route),
                           "الوضع المبسّط متعمّد يخفي \(route)")
        }
    }
}
