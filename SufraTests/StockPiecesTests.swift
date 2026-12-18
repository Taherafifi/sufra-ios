import XCTest
@testable import Sufra

/// ٢٠٢ — «بالقطعة» بتظهر وتختفي حسب حقل.
///
/// السيناريو (اتكتب قبل الكود): سطر «بالقطعة» في ورقة الصنف كان بيتحاط في `if let pieces`، فلو
/// الصنف مش متسجل عليه عدد قطع السطر بيختفي والورقة بتتغيّر من غير ما تقول ليه. المطلوب: السطر
/// دايمًا موجود، واللي مش متسجل بيتقال بكلامه.
final class StockPiecesTests: XCTestCase {

    func testMissingPiecesIsSaidNotHidden() {
        XCTAssertEqual(StockEngine.piecesText(nil), "مش متسجل")
        XCTAssertEqual(StockEngine.piecesText(0), "مش متسجل")
    }

    func testKnownPiecesIsTheNumber() {
        XCTAssertEqual(StockEngine.piecesText(12), "12 قطعة")
        XCTAssertEqual(StockEngine.piecesText(2.5), "2.5 قطعة")
    }
}
