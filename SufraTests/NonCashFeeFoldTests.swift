import XCTest
@testable import Sufra

/// بند ٦٤: أساسي مدفوع من بره الدرج (تحويل، مش كاش) لازم يتطوي مع القفل زيه زي الكاش.
///
/// القفل بيكتب رصيده المرحّل ناقص الأساسي. الصف غير النقدي كان بيفضل «مش متطوي»، فالأساسي بيتحسب
/// تاني كأنه مدفوع الشهر الجديد — مرتين.
final class NonCashFeeFoldTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    func testANonCashFeeIsFoldedAtTheCloseToo() throws {
        let fixture = """
        {"per":3,"cash0":5000,"perStart":"2026-12-01","fee":750,
         "officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
         "deps":[{"o":"o1","a":750,"cash":false,"folded":false,"d":"2026-12-02"}],
         "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":300,
                   "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":300}]}]}
        """
        let rawDoc = try raw(fixture)
        let before = try doc(rawDoc)
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first)
        XCTAssertEqual(row.feePaid, 750, accuracy: 0.001, "a fee paid outside the drawer is still a fee he paid")
        XCTAssertEqual(row.standing, -450, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.depositsCash(before), 0, accuracy: 0.001,
                       "no cash came into the drawer")

        let folded = try XCTUnwrap(MonthCloseEngine.fold(rawDoc, doc: before, today: "2027-01-01",
                                                         label: "ديسمبر"))
        let after = try doc(folded)

        XCTAssertEqual(after.deposits.count, 1, "the row is kept, not deleted")
        let kept = try XCTUnwrap(after.deposits.first)
        XCTAssertEqual(kept.amount, 750, accuracy: 0.001)
        XCTAssertTrue(kept.folded, "a fee already inside the carried balance is not this period's income")
        let afterRow = try XCTUnwrap(BalanceEngine.accounts(after).rows.first)
        XCTAssertEqual(afterRow.feePaid, 0, accuracy: 0.001)
        XCTAssertEqual(afterRow.standing, -450, accuracy: 0.001,
                       "the fee is charged once, inside what he carried")
        XCTAssertEqual(FinanceEngine.depositsCash(after), 0, accuracy: 0.001,
                       "the close does not invent cash in the drawer")
    }
}
