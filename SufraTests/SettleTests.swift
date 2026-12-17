import XCTest
@testable import Sufra

/// تصفية ضابط: his rule, in his words — an officer pays 750 أساسي, eats 350, and gets 400 back. The
/// net is his balance minus the fee he actually paid, the prorated fee is a line on the sheet and
/// nothing more, and the payment row carries the sheet's own figure.
final class SettleTests: XCTestCase {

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
