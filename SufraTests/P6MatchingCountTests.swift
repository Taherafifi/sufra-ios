import XCTest
@testable import Sufra

/// ١١٠ — جرد مطابق مابيقولش إنه اتسجّل.
///
/// السيناريو (اتكتب قبل الكود): الضابط بيعدّ الصنف، الفعلي طلع مساوي للدفتري، بيدوس «جرد».
/// المطلوب: الصنف يتسجل، والشاشة تقول له إنه اتسجل ومفيش فرق، والصنف يفضل زي ما هو.
/// اللي كان بيحصل: الخانة بتفضى ومفيش أي كلمة — مش عارف اتسجل ولا لأ.
final class P6MatchingCountTests: XCTestCase {

    func testAMatchingCountIsRecordedAndSaysSo() {
        let out = StockCount.outcome(counted: 40, book: 40, unitCost: 25)
        XCTAssertEqual(out, .same)
        XCTAssertTrue(StockCount.note(out, unit: "كيلو").contains("مفيش فرق"))
        XCTAssertTrue(StockCount.log(out, item: "أرز", counted: 40, book: 40).contains("جرد أرز"))
    }

    func testAMatchingCountMovesNoMoneyAndNoQuantity() {
        let out = StockCount.outcome(counted: 40, book: 40, unitCost: 25)
        XCTAssertEqual(StockCount.loss(out), 0, "مفيش تسوية على صنف مطابق")
        XCTAssertEqual(StockCount.delta(out), 0, "والرصيد زي ما هو")
    }

    func testAShortfallIsStillNamedAsAShortfall() {
        let out = StockCount.outcome(counted: 38, book: 40, unitCost: 25)
        XCTAssertEqual(out, .less(2, 50))
        XCTAssertEqual(StockCount.loss(out), -50, "العجز بيتسجل بتمنه")
        XCTAssertTrue(StockCount.note(out, unit: "كيلو").contains("عجز"))
    }

    func testASurplusIsNotCalledAShortfall() {
        let out = StockCount.outcome(counted: 43, book: 40, unitCost: 25)
        XCTAssertEqual(out, .more(3, 75))
        XCTAssertEqual(StockCount.loss(out), 75)
        XCTAssertTrue(StockCount.note(out, unit: "كيلو").contains("زيادة"))
    }

    func testTheSmallestRealDifferenceIsStillADifference() {
        let out = StockCount.outcome(counted: 40.5, book: 40, unitCost: 10)
        XCTAssertEqual(out, .more(0.5, 5))
        let noise = StockCount.outcome(counted: 40.00001, book: 40, unitCost: 10)
        XCTAssertEqual(noise, .same, "فرق مش موجود في الحقيقة مش عجز")
    }
}
