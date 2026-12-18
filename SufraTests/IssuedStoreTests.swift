import XCTest
@testable import Sufra

/// مخزن الصرف: اللي اتصرف للشيف، ناقص اللي اتطبخ منه وناقص اللي بايظ، وبتعديلاته هو.
/// بند ٢٤ — الكوميت الأول (البيانات).
final class IssuedStoreTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    func testTheIssuedStoreIsWhatWasIssuedLessWhatWasCookedAndSpoiled() throws {
        let d = try doc("""
        {"per":3,
         "iss":[{"k":"s","item":"أرز","unit":"كيلو","qty":2,"d":"2026-12-02","p":3}],
         "meals":[{"id":"m1","date":"2026-12-03","t":"l","name":"غدا","total":0,
                   "ings":[{"n":"أرز","s":"i","q":0.5,"p":0}]}],
         "waste":[{"item":"أرز","qty":0.2,"src":"i","v":0,"mode":"d","p":3}],
         "adjI":{"أرز":0.1}}
        """)
        let line = try XCTUnwrap(StockEngine.computeIssued(d).lines.first { $0.name == "أرز" })
        XCTAssertEqual(line.qty, 1.4, accuracy: 1e-9, "٢ اتصرفوا − ٠.٥ اتطبخوا − ٠.٢ بايظين + ٠.١ جرد")
        XCTAssertEqual(line.unitCost, 0, "اللي في الصرف مدفوع تمنه خلاص")
        XCTAssertEqual(StockEngine.computeIssued(d).totalValue, 0)
    }

    /// النثريات والغاز مش من مخزن الصرف: ليهم حساباتهم.
    func testIncidentalsAndGasAreNotInTheIssuedStore() throws {
        let d = try doc("""
        {"per":3,
         "iss":[{"k":"m","item":"صابون","unit":"قطعة","qty":5,"d":"2026-12-02","p":3},
                {"k":"gas","item":"أنبوبة","unit":"قطعة","qty":1,"d":"2026-12-02","p":3},
                {"k":"s","item":"أرز","unit":"كيلو","qty":3,"d":"2026-12-02","p":3}]}
        """)
        let names = StockEngine.computeIssued(d).lines.map { $0.name }
        XCTAssertEqual(names, ["أرز"])
    }

    /// مخزن المخزون مابيتغيّرش من الصرف: الاتنين منفصلين.
    func testTheMainStoreIsUntouchedByAnIssue() throws {
        let d = try doc("""
        {"per":3,
         "ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
         "iss":[{"k":"s","item":"أرز","unit":"كيلو","qty":4,"d":"2026-12-02","p":3}]}
        """)
        let main = try XCTUnwrap(StockEngine.compute(d).lines.first { $0.name == "أرز" })
        XCTAssertEqual(main.qty, 10, accuracy: 1e-9, "المخزون بيتحرك بالجرد والوجبات والهالك، مش بالصرف")
        let issued = try XCTUnwrap(StockEngine.computeIssued(d).lines.first { $0.name == "أرز" })
        XCTAssertEqual(issued.qty, 4, accuracy: 1e-9)
    }
}
