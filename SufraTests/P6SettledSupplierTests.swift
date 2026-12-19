import XCTest
@testable import Sufra

/// ١٥٥ — مورد خلّص حسابه مبقاش ممكن تفتح حركاته.
///
/// السيناريو (اتكتب قبل الكود): مورد رصيده بقى صفر يفضل في قايمة الموردين، والدوسة على صفه بتفتح
/// شاشته وحركاته القديمة. العيب: صف «مفيش مستحقات» كان نص ساكت بلا أي طريق لشاشة المورد، فالمورد
/// اللي خلّص اختفى باب حركاته.
final class P6SettledSupplierTests: XCTestCase {

    /// The demo battalion pays مورد الأرز the 200 left on his purchases, so his debt is exactly zero.
    /// His name has to stay in the books for the screen to be able to list him at all.
    func testAFullyPaidSupplierKeepsHisNameInTheBooks() {
        let debts = BalanceEngine.debts(DemoData.doc())
        guard let owed = debts["مورد الأرز"] else {
            return XCTFail("المورد اللي خلّص اختفى من الحسابات، فمفيش صف يتفتح")
        }
        XCTAssertEqual(owed, 0, accuracy: 0.005)
    }

    /// A supplier with nothing owed is one the screen must show quietly, not one it may drop.
    func testTheScreenHasASettledListToShow() {
        let debts = BalanceEngine.debts(DemoData.doc())
        let settled = debts.filter { abs($0.value) <= 0.005 }
        XCTAssertFalse(settled.isEmpty, "الديمو فيه مورد خلّص، فلازم يبان في «موردين مسجلين»")
    }
}
