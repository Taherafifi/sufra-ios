import XCTest
@testable import Sufra

/// رجوع التصفية: بند ٢٥ و٢٥ب — الصف اللي بيتعدّل، والفلوس اللي بتتاخد مرتين.
final class RestoreSettleTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    // MARK: ٢٥ — رجوع التصفية ما بيلمسش أساسي متطوي

    /// الشهر اللي فات ساب صف أساسي ٥٥٠ متطوي. في الفترة الجديدة دفع ٢٠٠ كمان، وأكل ١٠٠، فبقى
    /// «ياخد ١٠٠». رجوع التصفية كان بياخد المية من الصف المتطوي (٥٥٠ ← ٤٥٠) ويسيب الصف الجديد
    /// زي ما هو: رقم شهر مقفول اتغيّر، والصف اللي المفروض يتحاسب ما اتلمسش.
    func testRestoreTakesThePayoutFromThisPeriodsFeeNotAClosedMonthsRow() throws {
        let fixture = """
        {"per":3,"cash0":5000,"perStart":"2026-12-01",
         "officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
         "deps":[{"o":"o1","a":550,"cash":true,"folded":true,"d":"2026-11-02"},
                 {"o":"o1","a":200,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":100,
                   "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":100}]}]}
        """
        let before = try doc(try raw(fixture))
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first)
        XCTAssertEqual(row.feePaid, 200, accuracy: 0.001, "the folded month's fee is not this period's")
        XCTAssertEqual(row.balance, 100, accuracy: 0.001)
        let line = SettleEngine.line(officerID: row.officerID, name: row.name, balance: row.balance,
                                     feePaid: row.feePaid, feeRequired: 750,
                                     periodStart: "2026-12-01", today: "2026-12-31")
        XCTAssertEqual(line.net, -100, accuracy: 0.001, "he takes 100 back")

        let record = SettleEngine.record(line, date: "2026-12-31", why: "تصفية", id: "s1", at: 1000)
        let recordedRaw = try XCTUnwrap(SettleEngine.recorded(try raw(fixture), row: record))
        let paidRaw = try XCTUnwrap(SettleEngine.markedPaid(recordedRaw, settleID: "s1"))
        let cashBefore = FinanceEngine.cash(try doc(paidRaw))

        let backRaw = try XCTUnwrap(SettleEngine.restored(paidRaw, settleID: "s1"))
        let after = try doc(backRaw)

        let foldedRow = try XCTUnwrap(after.deposits.first { $0.folded })
        XCTAssertEqual(foldedRow.amount, 550, accuracy: 0.001,
                       "the closed month's fee row is a record of what he paid then, not a place to take a payout from")
        let openRow = try XCTUnwrap(after.deposits.first { !$0.folded })
        XCTAssertEqual(openRow.amount, 100, accuracy: 0.001, "this period's fee came down by what he took")

        let afterRow = try XCTUnwrap(BalanceEngine.accounts(after).rows.first)
        XCTAssertEqual(afterRow.feePaid, 100, accuracy: 0.001)
        XCTAssertEqual(afterRow.standing, 0, accuracy: 0.001, "his account is square again")
        XCTAssertEqual(FinanceEngine.cash(after), cashBefore, accuracy: 0.001,
                       "the money that left the drawer still reads as gone")
        XCTAssertTrue(after.settles.isEmpty, "the restore happened")
        XCTAssertEqual(after.officers.count, 1, "he is back on the roll")
    }

    // MARK: ٢٥ب — اللي خد أكتر من أساسيه ما ياخدهوش تاني

    /// أساسيه ٧٥٠، ودفع للميس ٤٠٠ زيادة عن اللي أكل، فالتصفية طلعت −١١٥٠: أساسيه كله + الـ٤٠٠ اللي
    /// ليه. الرجوع بيرجّعه للقايمة، بس الـ٤٠٠ كانوا لسه مكتوبين «ليه» — يعني تصفية تانية كانت
    /// هتدفعهم تاني.
    func testRestoreTurnsWhatHeTookAboveHisFeeIntoADebtOnHim() throws {
        let fixture = """
        {"per":3,"cash0":5000,"perStart":"2026-12-01",
         "officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
         "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
         "pays":[{"id":"p1","o":"o1","n":"محمود","a":400,"d":"2026-12-05","r":"الخزنة"}]}
        """
        let before = try doc(try raw(fixture))
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first)
        XCTAssertEqual(row.balance, -400, accuracy: 0.001, "he paid 400 more than he consumed")
        let line = SettleEngine.line(officerID: row.officerID, name: row.name, balance: row.balance,
                                     feePaid: row.feePaid, feeRequired: 750,
                                     periodStart: "2026-12-01", today: "2026-12-31")
        XCTAssertEqual(line.net, -1150, accuracy: 0.001, "his 750 fee and the 400 he was owed")

        let record = SettleEngine.record(line, date: "2026-12-31", why: "تصفية", id: "s1", at: 1000)
        let recordedRaw = try XCTUnwrap(SettleEngine.recorded(try raw(fixture), row: record))
        let paidRaw = try XCTUnwrap(SettleEngine.markedPaid(recordedRaw, settleID: "s1"))
        let cashBefore = FinanceEngine.cash(try doc(paidRaw))

        let backRaw = try XCTUnwrap(SettleEngine.restored(paidRaw, settleID: "s1"))
        let after = try doc(backRaw)

        let afterRow = try XCTUnwrap(BalanceEngine.accounts(after).rows.first)
        XCTAssertEqual(afterRow.feePaid, 0, accuracy: 0.001,
                       "his fee came out of the drawer with him, so none of it is still paid")
        XCTAssertEqual(afterRow.standing, 0, accuracy: 0.001,
                       "he took the 400 already, so it cannot still read as money he is owed")
        XCTAssertEqual(BalanceEngine.officerDue(after, "o1"), 400, accuracy: 0.001,
                       "what he took above his fee is money on him now")
        XCTAssertEqual(after.officerDues.count, 1)

        let payout = try XCTUnwrap(after.spends.first { $0.id == SettleEngine.restorePrefix + "s1" })
        XCTAssertEqual(payout.amount, 400, accuracy: 0.001, "the drawer really paid that out")
        XCTAssertEqual(after.deposits.reduce(0.0) { $0 + $1.amount }, 0, accuracy: 0.001,
                       "his fee could not cover it, so nothing of it came off the fee")
        XCTAssertEqual(FinanceEngine.cash(after), cashBefore, accuracy: 0.001,
                       "no pound appears or disappears when he comes back")
        XCTAssertEqual(after.officers.count, 1)
        XCTAssertTrue(after.settles.isEmpty)
    }
}
