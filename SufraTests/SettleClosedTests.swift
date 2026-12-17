import XCTest
@testable import Sufra

/// A settle that has been paid closes the account: the payout is money out of the drawer on his
/// account, nothing new can be charged or collected against it, and a figure frozen on the record is
/// not paid when the account has moved since.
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

    /// The record froze its figure when it was written. When the account has moved since, the sheet
    /// says so instead of paying an amount nothing on the account supports.
    func testASettleIsNotPaidOnAStaleFigure() throws {
        let open = try doc(noSettle)
        let live = try XCTUnwrap(SettleEngine.liveNet(open, officerID: "o1"))
        let matching = SettleEngine.recorded(try rawJSON(noSettle), row: [
            "id": "s1", "o": "o1", "n": "محمود", "net": live, "feePaid": 750,
            "feeProrated": 750, "paid": false, "d": "2026-12-31", "why": "تصفية"
        ])
        let current = try settleJSON(matching)
        XCTAssertNil(SettleEngine.staleReason(try docJSON(matching), current),
                     "a record that still matches the account is paid as written")

        let moved = SettleEngine.recorded(try rawJSON(noSettle), row: [
            "id": "s1", "o": "o1", "n": "محمود", "net": live - 100, "feePaid": 750,
            "feeProrated": 750, "paid": false, "d": "2026-12-31", "why": "تصفية"
        ])
        let stale = try settleJSON(moved)
        let why = try XCTUnwrap(SettleEngine.staleReason(try docJSON(moved), stale),
                                "an account that moved must not be paid on the old figure")
        XCTAssertTrue(why.contains("اتغيّر"), "the sentence says the account changed: \(why)")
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
