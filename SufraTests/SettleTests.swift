import XCTest
@testable import Sufra

/// تصفية ضابط: his rule, in his words — an officer pays 750 أساسي, eats 350, and gets 400 back. The
/// net is his balance minus the fee he actually paid, the prorated fee is a line on the sheet and
/// nothing more, and the payment row carries the sheet's own figure.
final class SettleTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// The document after the settle sheet is confirmed: the same rows the app writes, applied to
    /// the raw document, so the cash figure and the till are read off real data.
    private func settledDoc(_ before: BattalionData, _ line: SettleLine,
                            date: String) throws -> BattalionData {
        let raw = try XCTUnwrap(try JSONSerialization.jsonObject(
            with: JSONSerialization.data(withJSONObject: [
                "per": before.per, "cash0": before.cash0,
                "officers": [["id": "o1", "name": "محمود", "dep": 750.0, "req": 750.0]],
                // the fee the drawer actually received: the row the before-book is built on, carried
                // through, or the after-book is one the app would never write
                "deps": [["o": "o1", "a": 750.0, "cash": true, "folded": false, "d": "2026-12-02"]],
                "meals": before.meals.map { m in
                    ["id": m.id, "date": m.date, "t": m.t, "name": m.name, "total": m.total,
                     "eaters": m.eaters, "ings": [["n": "لحمة", "s": "b", "use": 1.0, "p": m.total]]]
                }
            ])) as? [String: Any])
        // the app's own two writes, not a hand-built copy of them: recorded, then marked paid, so the
        // after-book carries the movement, the folded deposit and the drawer's own base like the real one
        let why = SettleEngine.reason(name: line.name,
                                      direction: line.net > 0.005 ? .incoming : .outgoing)
        let record = SettleEngine.record(line, date: date, why: why, id: "s1", at: 1000)
        let recorded = try XCTUnwrap(SettleEngine.recorded(raw, row: record))
        let paid = try XCTUnwrap(SettleEngine.markedPaid(recorded, settleID: "s1"))
        return try JSONDecoder().decode(BattalionData.self,
                                       from: JSONSerialization.data(withJSONObject: paid))
    }

    private func line(balance: Double, feePaid: Double, required: Double = 750,
                      periodStart: String = "2026-12-01", today: String = "2026-12-31") -> SettleLine {
        SettleEngine.line(officerID: "o1", name: "محمود", balance: balance, feePaid: feePaid,
                          feeRequired: required, periodStart: periodStart, today: today)
    }

    /// A full month: he paid his 750, ate 350, and the sheet says «ياخد 400».
    func testAFullMonthSettlesOnFourHundredBack() {
        let full = line(balance: 350, feePaid: 750, periodStart: "2026-12-01", today: "2026-12-31")
        XCTAssertEqual(full.net, -400, accuracy: 0.001)
        XCTAssertEqual(full.headline, "ياخد 400")
        XCTAssertEqual(full.hePays, 0)
        XCTAssertEqual(full.messPays, 400, accuracy: 0.001)
    }

    /// 17 days out of 31: the prorated fee moves, and the net does not. Same 400 back.
    func testSeventeenDaysOfThirtyOneSettlesOnTheSameFourHundredBack() {
        let part = line(balance: 350, feePaid: 750, periodStart: "2026-12-01", today: "2026-12-17")
        XCTAssertEqual(part.feeProrated, 411.29, accuracy: 0.001)
        XCTAssertEqual(part.net, -400, accuracy: 0.001,
                       "the prorated fee is a display line: it does not move the net")
        XCTAssertEqual(part.headline, "ياخد 400")
    }

    /// The net is the balance minus the fee he paid, not the balance minus (paid − prorated).
    func testTheNetIsTheBalanceMinusTheFeeHePaid() {
        for paid in [0, 400, 750, 1100] {
            let one = line(balance: 1100, feePaid: Double(paid))
            XCTAssertEqual(one.net, 1100 - Double(paid), accuracy: 0.001,
                           "paid \(paid)")
        }
    }

    /// When he owes, the sheet's number is what he hands over, and the row written is that number.
    func testThePaymentRowCarriesTheSheetsNumber() {
        let owed = line(balance: 1100, feePaid: 750)
        XCTAssertEqual(owed.headline, "يدفع 350")
        XCTAssertEqual(owed.hePays, 350, accuracy: 0.001)

        let row = SettleEngine.paymentRow(officerID: "o1", name: "محمود", amount: owed.hePays,
                                          date: "2026-12-20", receivedBy: "الخزنة",
                                          id: "p1", at: 1000)
        XCTAssertEqual((row["a"] as? Double) ?? 0, owed.hePays, accuracy: 0.001,
                       "the row is the sheet's figure, not a recomputed one")
        XCTAssertEqual(row["o"] as? String, "o1")
        XCTAssertEqual(row["n"] as? String, "محمود", "the row keeps his name")
        XCTAssertEqual(row["d"] as? String, "2026-12-20")
        XCTAssertEqual(row["r"] as? String, "الخزنة")
    }

    /// A payment outlives the officer's row: the name written on it is still there to print.
    func testAPaymentKeepsItsNameAfterTheOfficerIsGone() throws {
        let json = """
        {"per": 3,
         "officers": [{"id":"o2","name":"سيد"}],
         "pays": [{"id":"p1","o":"o1","n":"محمود","a":1100,"d":"2026-12-20","r":"الخزنة"}]}
        """
        let doc = try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
        let pay = try XCTUnwrap(doc.pays.first)
        XCTAssertEqual(pay.officer, "o1")
        XCTAssertEqual(pay.officerName, "محمود",
                       "the officer is off the roll, and the line still has a name to print")
        XCTAssertTrue(doc.officers.contains { $0.id == pay.officer } == false)
    }

    /// A payment written before the name was stored reads an empty name, so the screen falls back to
    /// the roll and then to a plain label — never to a bare figure.
    func testAPaymentWithNoNameOnItFallsBackToAnEmptyName() throws {
        let json = """
        {"per": 3, "pays": [{"o":"o1","a":1100,"d":"2026-12-20","r":"الخزنة"}]}
        """
        let doc = try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
        XCTAssertEqual(try XCTUnwrap(doc.pays.first).officerName, "")
    }

    /// Taking money: the confirm writes a cash movement out of the drawer for the sheet's own
    /// figure, with the reason on it, so it shows in the money record and not only in الضباط.
    func testSettlingOutMovesTheDrawerDownByTheNet() throws {
        let before = try doc("""
        {"per": 3, "cash0": 5000,
         "officers": [{"id":"o1","name":"محمود","dep":750,"req":750}],
         "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals": [{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":350,
                    "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":350}]}]}
        """)
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first)
        let settled = SettleEngine.line(officerID: row.officerID, name: row.name,
                                        balance: row.balance, feePaid: 750, feeRequired: 750,
                                        periodStart: "2026-12-01", today: "2026-12-31")
        XCTAssertEqual(settled.net, -400, accuracy: 0.001)

        let after = try settledDoc(before, settled, date: "2026-12-31")
        XCTAssertEqual(FinanceEngine.cash(before) - FinanceEngine.cash(after), 400, accuracy: 0.001,
                       "the cash box goes down by the net he takes")

        let spend = try XCTUnwrap(after.spends.first)
        XCTAssertEqual(spend.amount, 400, accuracy: 0.001, "the movement carries the sheet's figure")
        XCTAssertEqual(spend.k, "settle")
        XCTAssertEqual(spend.why, "تصفية محمود — خرج من الميس")
        XCTAssertTrue(spend.why.contains("خرج من الميس"))

        let line = try XCTUnwrap(FinanceEngine.ledgerRows(after, today: "2026-12-31")
            .first { $0.o > 0.005 })
        XCTAssertEqual(line.o, 400, accuracy: 0.001)
        XCTAssertEqual(line.t, "تصفية محمود — خرج من الميس",
                       "the money record says why the drawer went down")
    }

    /// A departure settlement is not a payment against a supplier's debt: the books must not raise
    /// «سداد زيادة» for a man who owes nothing.
    func testSettlingOutRaisesNoOverpaymentFinding() throws {
        let before = try doc("""
        {"per": 3, "cash0": 5000,
         "officers": [{"id":"o1","name":"محمود","dep":750,"req":750}],
         "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals": [{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":350,
                    "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":350}]}]}
        """)
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first)
        let settled = SettleEngine.line(officerID: row.officerID, name: row.name,
                                        balance: row.balance, feePaid: 750, feeRequired: 750,
                                        periodStart: "2026-12-01", today: "2026-12-31")
        let after = try settledDoc(before, settled, date: "2026-12-31")
        XCTAssertFalse(BalanceEngine.debts(after).keys.contains("محمود"),
                       "a settle row does not put the officer in the supplier ledger")
        let over = AuditEngine.findings(after, today: "2026-12-31")
            .filter { $0.title.contains("سداد زيادة") }
        XCTAssertTrue(over.isEmpty, "a clean book stays quiet: \(over.map(\.title))")
    }

    /// Paying: the confirm writes the receipt for the sheet's own figure, and the drawer goes up.
    func testSettlingInMovesTheDrawerUpByTheNet() throws {
        let before = try doc("""
        {"per": 3, "cash0": 5000,
         "officers": [{"id":"o1","name":"محمود","dep":750,"req":750}],
         "deps":[{"o":"o1","a":750,"cash":true,"folded":false,"d":"2026-12-02"}],
         "meals": [{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":1100,
                    "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":1100}]}]}
        """)
        let row = try XCTUnwrap(BalanceEngine.accounts(before).rows.first)
        let settled = SettleEngine.line(officerID: row.officerID, name: row.name,
                                        balance: row.balance, feePaid: 750, feeRequired: 750,
                                        periodStart: "2026-12-01", today: "2026-12-31")
        XCTAssertEqual(settled.net, 350, accuracy: 0.001)

        let after = try settledDoc(before, settled, date: "2026-12-31")
        XCTAssertEqual(FinanceEngine.cash(after) - FinanceEngine.cash(before), 350, accuracy: 0.001,
                       "the cash box goes up by the net he pays")

        let pay = try XCTUnwrap(after.pays.first)
        XCTAssertEqual(pay.amount, 350, accuracy: 0.001, "the receipt carries the sheet's figure")
        XCTAssertEqual(pay.officerName, "محمود")
        XCTAssertEqual(pay.why, "تصفية محمود — سدّد حسابه وساب الميس")

        // the receipt is found by its own line, not by being the first inflow: his fee came in before
        // it and keeps its row in the book, because that money is in the drawer and the receipt is
        // what adds to it
        let rows = FinanceEngine.ledgerRows(after, today: "2026-12-31")
        let line = try XCTUnwrap(rows.first { $0.t == "تصفية محمود — سدّد حسابه وساب الميس" })
        XCTAssertEqual(line.i, 350, accuracy: 0.001)
        XCTAssertGreaterThan(line.k, 0, "a receipt, not the opening row")
        let fee = try XCTUnwrap(rows.first { $0.t.contains("أساسي الميس دخل الخزنة") })
        XCTAssertEqual(fee.i, 750, accuracy: 0.001,
                       "his fee stays in the drawer and in the book after he leaves")
    }

    /// The prorated fee is the fee for the days he served, clamped to the period.
    func testTheProratedFeeCoversTheDaysServed() {
        XCTAssertEqual(SettleEngine.prorated(fee: 750, servedDays: 31, periodDays: 31), 750)
        XCTAssertEqual(SettleEngine.prorated(fee: 750, servedDays: 17, periodDays: 31), 411.29,
                       accuracy: 0.001)
        XCTAssertEqual(SettleEngine.prorated(fee: 750, servedDays: 0, periodDays: 31), 0)
        XCTAssertEqual(SettleEngine.prorated(fee: 750, servedDays: 40, periodDays: 31), 750,
                       "a served count past the period is clamped to it")
        XCTAssertEqual(SettleEngine.prorated(fee: 0, servedDays: 10, periodDays: 31), 0)
        XCTAssertEqual(SettleEngine.prorated(fee: 750, servedDays: 10, periodDays: 0), 0)
    }

    /// The period's days come off the document's own start date, and a period with no start date has
    /// no prorated answer — the sheet then shows the whole fee.
    func testTheDaysComeFromThePeriodStart() throws {
        let span = try XCTUnwrap(SettleEngine.days(periodStart: "2026-12-01", today: "2026-12-17"))
        XCTAssertEqual(span.served, 17)
        XCTAssertEqual(span.total, 31)
        XCTAssertNil(SettleEngine.days(periodStart: "", today: "2026-12-17"))

        let noStart = SettleEngine.line(officerID: "o1", name: "محمود", balance: 350, feePaid: 750,
                                        feeRequired: 750, periodStart: "", today: "2026-12-17")
        XCTAssertEqual(noStart.feeProrated, 750, "no start date: the whole fee is the shown share")
        XCTAssertEqual(noStart.net, -400, accuracy: 0.001, "and the net is still his rule")
    }
}
