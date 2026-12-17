import XCTest
@testable import Sufra

/// The figures are pinned to the web app's own ledgerRows(), cash() and dayLines() over this
/// exact fixture, with one deliberate difference where the web contradicts itself: a departed
/// officer's deposit rows leave the book when the cash figure lets them go. That difference is
/// named where it bites.
///
/// The fixture still carries two rows under `mv`, one in and one out, because a document
/// written by an older build can. They are not money: neither the drawer figure nor the book
/// reads them, and the numbers here are the ones the same document gives without them.
final class FinanceEngineTests: XCTestCase {

    /// The fee paid is one fact and the deposit rows are it: a row moves الخزنة and الحساب and
    /// الضباط and التصفية together, instead of a number on his row that only some screens read.
    func testTheFeePaidIsTheDepositRow() throws {
        let withRow = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"fee":100,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","req":100}],
         "deps":[{"o":"o1","a":300,"cash":true,"folded":false,"d":"2026-12-02"}]}
        """.utf8))
        let officer = try XCTUnwrap(withRow.officers.first)
        XCTAssertEqual(FinanceEngine.feePaid(withRow, officer), 300, accuracy: 0.001,
                       "the row is what he paid")
        XCTAssertEqual(RosterEngine.rows(withRow, today: "").first?.paid ?? 0, 300, accuracy: 0.001,
                       "and الضباط reads it")
        XCTAssertEqual(FinanceEngine.depositsCash(withRow), 300, accuracy: 0.001,
                       "and الخزنة holds it")

        let legacy = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"fee":100,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","req":100,"dep":40}]}
        """.utf8))
        let old = try XCTUnwrap(legacy.officers.first)
        XCTAssertEqual(FinanceEngine.feePaid(legacy, old), 40, accuracy: 0.001,
                       "a document written before the rows existed still reads its own figure")
    }

    private let today = "2026-12-11"

    private let fixture = """
    {
      "per": 3,
      "perStart": "2026-12-01",
      "cash0": 500,
      "fee": 100,
      "officers": [{"id":"o1","name":"محمود","dep":100,"req":100},{"id":"o2","name":"سيد","req":100}],
      "deps": [{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
      "pays": [{"o":"o1","a":100,"d":"2026-12-10","r":"الخزنة"}],
      "buys": [
        {"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"p":3,"d":"2026-12-10"},
        {"item":"غاز","unit":"أنبوبة","qty":1,"total":150,"paid":150,"p":3,"cu":false,"d":"2026-12-11"},
        {"item":"قديم","unit":"كيلو","qty":1,"total":50,"paid":50,"p":2,"d":"2026-12-01"}
      ],
      "sp": [{"who":"مورد","a":200,"d":"2026-12-11","p":3}],
      "mv": [{"dir":"in","a":75,"why":"فكة","d":"2026-12-11","p":3},
             {"dir":"out","a":25,"why":"تاكسي","d":"2026-12-11","p":3}],
      "cl": [{"k":"adv","who":"محمود","a":50,"d":"2026-12-11","p":3},
             {"k":"ret","who":"سيد","a":20,"d":"2026-12-11","p":3}],
      "gas": 0,
      "misc": 0,
      "meals": [{"date":"2026-12-11","name":"غدا","total":600,"eaters":["o1","o2","o3"],
                 "g":{"n":2,"mode":"c","who":"ضيوف"}}],
      "short": [{"from":"عسكري","pays":[{"a":30,"p":3}]}],
      "offGone": [{"dep":40}],
      "days": []
    }
    """

    private func doc() throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(fixture.utf8))
    }

    /// A «مصروف» row is cash out of the drawer and it reduces what that person is owed. The row
    /// carries the web's own keys, so both clients write and read the same thing.
    func testASpendRowLeavesTheDrawerAndReducesTheDebt() throws {
        let row = SpendEngine.row(who: "مورد الغاز", amount: 120, date: "2026-12-16",
                                  period: 3, id: "s1", at: 1766000000000)
        XCTAssertEqual(row["who"] as? String, "مورد الغاز")
        XCTAssertEqual(row["a"] as? Double ?? 0, 120, accuracy: 0.001)
        XCTAssertEqual(row["p"] as? Double ?? 0, 3, accuracy: 0.001)
        XCTAssertEqual(row["id"] as? String, "s1")
        XCTAssertEqual(row["at"] as? Double ?? 0, 1766000000000, accuracy: 0.001)

        let data = try JSONSerialization.data(withJSONObject: ["per": 3, "cash0": 1000, "sp": [row]])
        let d = try JSONDecoder().decode(BattalionData.self, from: data)
        XCTAssertEqual(FinanceEngine.cash(d), 880, accuracy: 0.001, "the 120 left the drawer")
        XCTAssertEqual(BalanceEngine.debts(d)["مورد الغاز"] ?? 0, -120, accuracy: 0.001,
                       "and it went against what he was owed")
        XCTAssertTrue(FinanceEngine.ledgerRows(d, today: "2026-12-16").contains { $0.t.contains("سداد") },
                      "the ledger sees it")
    }

    func testCash() throws {
        // 500 + 240 guest cash + 100 deposit + 100 payment − 470 paid purchases − 50 custody
        // + 20 returned − 200 paid to a supplier + 30 shortage. The 75 in and 25 out that the old
        // build wrote are not counted: nothing without an owner moves the drawer.
        // The 40 on the record of the officer who left is not here either: his deposit went out of
        // the drawer with him, and his departure settlement is what records the money that moved.
        XCTAssertEqual(FinanceEngine.cash(try doc()), 270, accuracy: 0.001)
    }

    func testLedger() throws {
        let rows = FinanceEngine.ledgerRows(try doc(), today: today)
        XCTAssertEqual(rows.count, 10, "no line for the two rows the old build left behind")

        XCTAssertEqual(rows[0].t, "رصيد افتتاحي (مرحّل)")
        XCTAssertEqual(rows[0].bal, 500, accuracy: 0.001)

        XCTAssertEqual(rows[1].t, "أساسي الميس دخل الخزنة: محمود")
        XCTAssertEqual(rows[1].i, 100, accuracy: 0.001)
        XCTAssertEqual(rows[1].bal, 600, accuracy: 0.001)

        XCTAssertEqual(rows[2].t, "دفعة من محمود")
        XCTAssertEqual(rows[3].t, "مشتريات أرز")
        XCTAssertEqual(rows[3].o, 320, accuracy: 0.001)
        XCTAssertEqual(rows[3].bal, 380, accuracy: 0.001)

        // guest cash: 2 guests x (600 / (3 eaters + 2 guests)) = 240
        XCTAssertEqual(rows[4].t, "كاش ضيف: ضيوف — غدا")
        XCTAssertEqual(rows[4].i, 240, accuracy: 0.001)
        XCTAssertEqual(rows[4].bal, 620, accuracy: 0.001)

        // a shortage payment carries no date, so it sorts last and is not "today"
        XCTAssertEqual(rows[9].t, "تحصيل عجز استلام من عسكري")
        XCTAssertEqual(rows[9].bal, 270, accuracy: 0.001)
    }

    func testTodayLines() throws {
        let d = FinanceEngine.dayLines(try doc(), today: today, day: today)
        XCTAssertEqual(d.rows.count, 5)
        XCTAssertEqual(d.inn, 260, accuracy: 0.001)
        XCTAssertEqual(d.out, 400, accuracy: 0.001)
        XCTAssertEqual(d.net, -140, accuracy: 0.001)
    }

    /// The book and the cash figure are two sums of the same drawer, so they end at the same
    /// number. The web app's own two figures differ here by the departed officer's 40 — its
    /// book goes on showing that deposit after its cash figure lets it go — and that is the
    /// difference the drawer alarm used to report as a fault on a clean book.
    func testTheBookEndsAtTheDrawerCash() throws {
        let d = try doc()
        let rows = FinanceEngine.ledgerRows(d, today: today)
        XCTAssertEqual(rows.last!.bal, 270, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.cash(d), 270, accuracy: 0.001)
    }

    /// A row an older build wrote under `mv` is data, not money. It stays in the document, and
    /// the drawer figure and the book come out exactly the same with it there.
    func testALeftoverManualMovementCountsForNothing() throws {
        let plain = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"perStart":"2026-12-01","cash0":500,
         "officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}]}
        """.utf8))
        let leftover = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"perStart":"2026-12-01","cash0":500,
         "officers":[{"id":"o1","name":"محمود","dep":100,"req":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
         "mv":[{"dir":"in","a":75,"why":"فكة","d":"2026-12-11","p":3},
               {"dir":"out","a":25,"why":"تاكسي","d":"2026-12-11","p":3}]}
        """.utf8))
        XCTAssertEqual(FinanceEngine.cash(leftover), FinanceEngine.cash(plain), accuracy: 0.001)
        let a = FinanceEngine.ledgerRows(plain, today: today).map { $0.t }
        let b = FinanceEngine.ledgerRows(leftover, today: today).map { $0.t }
        XCTAssertEqual(a, b, "no line, no balance and no total changes because of it")
    }
}
