import XCTest
@testable import Sufra

/// ١٣٦ — فحص الوحدات بيدخل فيه النثريات والغاز.
///
/// السيناريو (اتكتب قبل الكود): فحص «الصنف اتسجل بوحدات مش قابلة للتحويل» كان بيلف على كل
/// `doc.buys`، فسطر نثريات (نوعه m) أو أنبوبة غاز (نوعها gas) بيتقال عليها إنها بتلخبط المخزون،
/// وهي أصلاً مش بتدخل المخزون (`StockEngine` بيتخطاهم). المطلوب: الاتنين ما يطلعوش، والصنف
/// الحقيقي اللي وحداته متضاربة يفضل يطلع.
final class AuditUnitsCheckTests: XCTestCase {

    private let today = "2026-12-15"

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func ids(_ d: BattalionData) -> [String] {
        AuditEngine.findings(d, today: today).map(\.id)
    }

    func testSundriesAndGasAreNotNamedByTheUnitsCheck() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "buys":[{"id":"b1","item":"صابون","unit":"قطعة","qty":5,"total":100,"paid":100,"k":"m","per":3,"d":"2026-12-02"},
                 {"id":"b2","item":"صابون","unit":"كيس","qty":1,"total":40,"paid":40,"k":"m","per":3,"d":"2026-12-03"},
                 {"id":"b3","item":"غاز","unit":"أنبوبة","qty":1,"total":300,"paid":300,"k":"gas","per":3,"d":"2026-12-04"},
                 {"id":"b4","item":"غاز","unit":"قطعة","qty":1,"total":300,"paid":300,"k":"gas","per":3,"d":"2026-12-05"}]}
        """)
        let found = ids(d)
        XCTAssertFalse(found.contains("audit:units:صابون"), "النثريات مش مخزون: \(found)")
        XCTAssertFalse(found.contains("audit:units:غاز"), "الغاز مش مخزون: \(found)")
    }

    func testARealStockItemWithUnitsThatCannotBeConvertedIsStillNamed() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":10,"total":300,"paid":300,"k":"f","per":3,"d":"2026-12-02"},
                 {"id":"b2","item":"أرز","unit":"شيكارة","qty":1,"total":900,"paid":900,"k":"f","per":3,"d":"2026-12-03"}]}
        """)
        XCTAssertTrue(ids(d).contains("audit:units:أرز"), "الصنف الحقيقي بوحدات متضاربة لازم يفضل يطلع")
    }
}
