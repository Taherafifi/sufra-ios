import XCTest
@testable import Sufra

/// ١٨٤ — شاشة المورد مفيها طريق للسداد ولا لتفاصيل الشراء.
///
/// السيناريو (اتكتب قبل الكود): من «حركاته» على مورد، شاشته فيها كل بضاعته — مسدّدة ومتبقية — وكل
/// سطر بيفتح تفاصيل الشراء، وفيه «سداد» من نفس الشاشة. العيب: القايمة كانت بتقفل على اللي ليه
/// متبقي بس، والسطر الأخير كان بيقول له ارجع لـ«الموردين» عشان تدفع.
final class P6SupplierAccountTests: XCTestCase {

    private func doc(_ rows: [(String, Double, Double)]) -> BattalionData {
        var json = #"{"buys":["#
        json += rows.map { row in
            #"{"id":"\#(row.0)","item":"\#(row.0)","unit":"كيلو","qty":1,"total":\#(row.1),"paid":\#(row.2),"who":"مورد اللحوم","d":"2026-12-05"}"#
        }.joined(separator: ",")
        json += #"]}"#
        return try! JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    func testASettledPurchaseStaysOnTheAccount() {
        let account = SupplierAccount.lines(doc([("b1", 800, 800)]), supplier: "مورد اللحوم")
        XCTAssertEqual(account.count, 1, "البضاعة المسدّدة مابتختفيش من حسابه")
        XCTAssertTrue(account[0].settled)
        XCTAssertEqual(account[0].remaining, 0, accuracy: 0.005)
    }

    func testWhatIsOwedIsWhatIsLeftOnEachPurchase() {
        let account = SupplierAccount.lines(doc([("b1", 800, 600), ("b2", 4300, 4300)]),
                                            supplier: "مورد اللحوم")
        XCTAssertEqual(SupplierAccount.owed(account), 200, accuracy: 0.005)
        XCTAssertEqual(account.filter { $0.settled }.count, 1)
    }

    func testAnotherSupplierIsNotOnHisAccount() {
        let account = SupplierAccount.lines(doc([("b1", 800, 0)]), supplier: "مورد الأرز")
        XCTAssertTrue(account.isEmpty)
    }
}
