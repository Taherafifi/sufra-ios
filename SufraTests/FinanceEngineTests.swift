import XCTest
@testable import Sufra

/// The figures are pinned to the web app's own ledgerRows(), cash() and dayLines() over this
/// exact fixture, with two deliberate differences where the web contradicts itself: the book
/// here shows a departed officer's deposit, which the web's cash figure counts and its book
/// does not, and a manual movement counts only in its own month, which the web's book does and
/// its cash figure does not. Both differences are named at the assertions that turn on them.
final class FinanceEngineTests: XCTestCase {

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

    func testCash() throws {
        XCTAssertEqual(FinanceEngine.cash(try doc()), 360, accuracy: 0.001)
    }

    func testLedger() throws {
        let rows = FinanceEngine.ledgerRows(try doc(), today: today)
        XCTAssertEqual(rows.count, 13)

        XCTAssertEqual(rows[0].t, "رصيد افتتاحي (مرحّل)")
        XCTAssertEqual(rows[0].bal, 500, accuracy: 0.001)

        // the 40 the officer who left had in the mess is money the drawer holds: the cash
        // figure has always counted it, so the book shows it too, on the period's first day
        XCTAssertEqual(rows[1].t, "أساسي الميس من ضابط مشي")
        XCTAssertEqual(rows[1].i, 40, accuracy: 0.001)
        XCTAssertEqual(rows[1].bal, 540, accuracy: 0.001)

        XCTAssertEqual(rows[2].t, "أساسي الميس دخل الخزنة: محمود")
        XCTAssertEqual(rows[2].i, 100, accuracy: 0.001)
        XCTAssertEqual(rows[2].bal, 640, accuracy: 0.001)

        XCTAssertEqual(rows[3].t, "دفعة من محمود")
        XCTAssertEqual(rows[3].bal, 740, accuracy: 0.001)

        XCTAssertEqual(rows[4].t, "مشتريات أرز")
        XCTAssertEqual(rows[4].o, 320, accuracy: 0.001)
        XCTAssertEqual(rows[4].bal, 420, accuracy: 0.001)

        // guest cash: 2 guests x (600 / (3 eaters + 2 guests)) = 240
        XCTAssertEqual(rows[5].t, "كاش ضيف: ضيوف — غدا")
        XCTAssertEqual(rows[5].i, 240, accuracy: 0.001)
        XCTAssertEqual(rows[5].bal, 660, accuracy: 0.001)

        // a shortage payment carries no date, so it sorts last and is not "today"
        XCTAssertEqual(rows[12].t, "تحصيل عجز استلام من عسكري")
        XCTAssertEqual(rows[12].bal, 360, accuracy: 0.001)
    }

    func testTodayLines() throws {
        let d = FinanceEngine.dayLines(try doc(), today: today, day: today)
        XCTAssertEqual(d.rows.count, 7)
        XCTAssertEqual(d.inn, 335, accuracy: 0.001)
        XCTAssertEqual(d.out, 425, accuracy: 0.001)
        XCTAssertEqual(d.net, -90, accuracy: 0.001)
    }

    /// The book and the cash figure are two sums of the same drawer, so they end at the same
    /// number. The web app's own two figures differ here by the departed officer's 40 — its
    /// cash counts that deposit and its book leaves it out — and that is the difference the
    /// drawer alarm used to report as a fault on a clean book.
    func testTheBookEndsAtTheDrawerCash() throws {
        let d = try doc()
        let rows = FinanceEngine.ledgerRows(d, today: today)
        XCTAssertEqual(rows.last!.bal, 360, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.cash(d), 360, accuracy: 0.001)
    }
}
