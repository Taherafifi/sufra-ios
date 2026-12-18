import XCTest
@testable import Sufra

/// ١٥١ — قيد بداية المدة بيتعرض من غير تاريخ.
///
/// السيناريو (اتكتب قبل الكود): `OpeningBalanceView` بيكتب القيد بتاريخ (`"d"`) و`SupplierDebt`
/// كان بيقرا الاسم والمبلغ بس، فالصف بيوري المبلغ من غير تاريخ. المطلوب: الموديل يقرا التاريخ
/// ويعرضه، والصف القديم اللي مالهوش تاريخ يفضل فاضي — مش تاريخ مخترع.
final class SupplierDebtDateTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    func testTheDebtRowCarriesItsDate() throws {
        let d = try doc("""
        {"per":3,"odebt":[{"who":"مورد اللحوم","a":600,"d":"2026-12-02"}]}
        """)
        XCTAssertEqual(d.supplierDebts.count, 1)
        XCTAssertEqual(d.supplierDebts[0].d, "2026-12-02")
        XCTAssertFalse(HomeEngine.dayLabel(d.supplierDebts[0].d).isEmpty)
    }

    func testAnOldRowWithoutADateStaysEmpty() throws {
        let d = try doc("""
        {"per":3,"odebt":[{"who":"مورد اللحوم","a":600}]}
        """)
        XCTAssertEqual(d.supplierDebts[0].d, "", "مافيش تاريخ مخترع لصف قديم")
    }
}
