import XCTest
@testable import Sufra

/// A settle that has been paid closes the account: the payout is money out of the drawer on his
/// account, nothing new can be charged or collected against it, and the figure that moves is the one
/// the account stands at when the money moves, not the one frozen when it was recorded.
final class SettleClosedTests: XCTestCase {

    /// محمود paid his 750 fee and ate 350: his settle pays him back 400 and closes his account.
    private let closed = """
    {"per": 3, "cash0": 5000, "perStart": "2026-12-01",
     "officers": [{"id":"o1","name":"محمود","dep":750,"req":750}],
     "deps": [{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "meals": [{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":350,
                "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":350}]}],
     "settle": [{"id":"s1","o":"o1","n":"محمود","net":-400,"feePaid":750,"feeProrated":750,
                 "paid":true,"d":"2026-12-31","why":"تصفية محمود — خرج من الميس"}]}
    """

    /// The same account with the settle recorded and never paid: nothing moved, so nothing was paid out.
    private let stillOpen = """
    {"per": 3, "cash0": 5000, "perStart": "2026-12-01",
     "officers": [{"id":"o1","name":"محمود","dep":750,"req":750}],
     "deps": [{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "meals": [{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":350,
                "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":350}]}],
     "settle": [{"id":"s1","o":"o1","n":"محمود","net":-400,"feePaid":750,"feeProrated":750,
                 "paid":false,"d":"2026-12-31","why":"تصفية محمود — خرج من الميس"}]}
    """

    /// The same account with no settle on it at all: `recorded` writes the row the test asks for.
    private let noSettle = """
    {"per": 3, "cash0": 5000, "perStart": "2026-12-01",
     "officers": [{"id":"o1","name":"محمود","dep":750,"req":750}],
     "deps": [{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
     "meals": [{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":350,
                "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":350}]}]}
    """

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func settle(_ json: String) throws -> SettleRecord {
        try XCTUnwrap(try doc(json).settles.first)
    }

    /// بند ٨٧: تصفية اتسجلت قبل ما سطر «نصيبه عن أيام الخدمة» يتشال لسه بتتقرا. المفتاح القديم
    /// بيتجاهل، والأرقام اللي بتفرق — الصافي وأساسي الميس اللي دفعه — بتوصل زي ما هي.
    func testASettleRecordedWithTheOldPerDayFieldStillReads() throws {
        let s = try settle(closed)
        XCTAssertEqual(s.net, -400, accuracy: 0.001)
        XCTAssertEqual(s.feePaid, 750, accuracy: 0.001)
        XCTAssertEqual(s.name, "محمود")
        XCTAssertTrue(s.paid)
        XCTAssertFalse(s.d.isEmpty, "and the day it moved still reads")
    }

    /// The payout is on his account as its own line. Without it the columns stop short of the figure
    /// at the bottom by exactly what he took back.
    func testAPaidSettleNamesWhatItPaidBackOnHisStatement() throws {
        let row = try XCTUnwrap(BalanceEngine.accounts(try doc(closed)).rows.first)
        XCTAssertEqual(row.takenBack, 400, accuracy: 0.001,
                       "he paid 750 and ate 350, so the mess paid him back 400")
        let line = try XCTUnwrap(StatementEngine.lines(row)
            .first { $0.label == "اللي أخده وقت التصفية" })
        XCTAssertEqual(line.value, 400, accuracy: 0.001)
    }

    /// «لسه» is not money moved: a settle that has not been paid has paid nothing back.
    func testAnUnpaidSettlePaysNothingBack() throws {
        let row = try XCTUnwrap(BalanceEngine.accounts(try doc(stillOpen)).rows.first)
        XCTAssertEqual(row.takenBack, 0, accuracy: 0.001)
        XCTAssertEqual(StatementEngine.lines(row)
            .first { $0.label == "اللي أخده وقت التصفية" }?.value ?? 0, 0, accuracy: 0.001)
    }

    /// The statement still adds up for a settled man: the parts reach الإجمالي, and what is left on
    /// the row is الإجمالي less what he paid, less his fee, plus what he took back.
    func testTheStatementAddsUpForASettledMan() throws {
        for row in BalanceEngine.accounts(try doc(closed)).rows {
            let lines = StatementEngine.lines(row)
            let parts = lines.filter { !$0.isTotal }.reduce(0.0) { $0 + $1.value }
            let total = try XCTUnwrap(lines.first { $0.label == "الإجمالي" })
            let paid = try XCTUnwrap(lines.first { $0.label == "المدفوع" })
            let fee = try XCTUnwrap(lines.first { $0.label == "أساسي الميس اللي دفعه" })
            let taken = try XCTUnwrap(lines.first { $0.label == "اللي أخده وقت التصفية" })
            XCTAssertEqual(parts, total.value, accuracy: 0.01, "the parts must equal الإجمالي")
            XCTAssertEqual(total.value - paid.value - fee.value + taken.value, row.standing,
                           accuracy: 0.01,
                           "الإجمالي − المدفوع − الأساسي + اللي أخده is what is left on the row")
        }
    }

    /// The record froze its figure when it was written. He pays what he owes at the moment of
    /// payment, so the movement carries the live net and the record is brought to it — and once it is
    /// paid it never moves again.
    func testAPaidSettleCarriesTheLiveFigureThenStaysFrozen() throws {
        let open = try doc(noSettle)
        let live = try XCTUnwrap(SettleEngine.liveNet(open, officerID: "o1"))
        let standing = try XCTUnwrap(BalanceEngine.accounts(open).rows.first).standing
        XCTAssertEqual(live, standing, accuracy: 0.001,
                       "the live net is the standing the sheet prints, not the standing less the fee again")

        let recorded = try XCTUnwrap(SettleEngine.recorded(try rawJSON(noSettle), row: [
            "id": "s1", "o": "o1", "n": "محمود", "net": live - 100, "feePaid": 750,
            "feeProrated": 750, "paid": false, "d": "2026-12-31", "why": "تصفية"
        ]))
        let stale = try settleJSON(recorded)
        let note = try XCTUnwrap(SettleEngine.movedNote(try docJSON(recorded), stale),
                                 "the sheet says the numbers moved before the press")
        XCTAssertTrue(note.contains("الفرق"), "the sentence names the difference: \(note)")

        let paidRaw = try XCTUnwrap(SettleEngine.markedPaid(recorded, settleID: "s1", net: live))
        let paid = try settleJSON(paidRaw)
        XCTAssertEqual(paid.net, live, accuracy: 0.001, "the record carries the figure that was paid")
        // محمود paid more than he ate, so the settle pays him back: the movement is money out of the
        // drawer, written on «sp» — not money in on «pays». The fixture is a payout, and the test used
        // to read the wrong side.
        XCTAssertNil(paidRaw["pays"], "a payout is not also recorded as money in")
        let spends = try XCTUnwrap(paidRaw["sp"] as? [[String: Any]])
        XCTAssertEqual(spends.count, 1, "one movement, not two")
        XCTAssertEqual((spends[0]["a"] as? NSNumber)?.doubleValue ?? 0, abs(live), accuracy: 0.001,
                       "the movement moves the figure that was paid")
        XCTAssertNil(SettleEngine.movedNote(try docJSON(paidRaw), paid),
                     "a paid settle is frozen: nothing more is said about moving")

        let again = try XCTUnwrap(SettleEngine.markedPaid(paidRaw, settleID: "s1", net: live + 500))
        XCTAssertEqual(try settleJSON(again).net, live, accuracy: 0.001,
                       "a paid settle does not move again")
        XCTAssertEqual((again["sp"] as? [[String: Any]])?.count, 1, "and still one movement")
    }

    /// Once his settle is paid his account is closed, so food and payments are refused with a way out.
    func testASettledManTakesNoNewFoodOrPayment() throws {
        let why = try XCTUnwrap(SettleEngine.settledProblem(try doc(closed), officerID: "o1"))
        XCTAssertTrue(why.contains("اتصفّى"), "the sentence says he was settled: \(why)")
        XCTAssertTrue(why.contains("الشهر"), "and names the way out: \(why)")
        XCTAssertNil(SettleEngine.settledProblem(try doc(stillOpen), officerID: "o1"),
                     "«لسه» has moved nothing, so his account is still open")
    }

    // MARK: - raw document helpers

    private func rawJSON(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func docJSON(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    private func settleJSON(_ raw: [String: Any]) throws -> SettleRecord {
        try XCTUnwrap(try docJSON(raw).settles.first, "the recorded settle must decode")
    }
}
