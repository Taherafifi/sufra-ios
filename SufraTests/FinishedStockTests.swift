import XCTest
@testable import Sufra

/// ١٦٢ — المخزون بيخفي الأصناف الخالصة ما عدا أول واحد.
///
/// السيناريو (اتكتب قبل الكود): كارت «محتاج انتباه» كان بياخد `finished.first`، والباقي بيختفي
/// من القايمة (لأن رصيده صفر) ومن الكارت (لأنه مش الأول). المطلوب: كل اللي خلص بيظهر.
final class FinishedStockTests: XCTestCase {

    private func line(_ name: String, _ qty: Double) -> StockLine {
        StockLine(name: name, unit: "كيلو", qty: qty, ratio: 0, unitCost: 0)
    }

    func testEveryFinishedItemIsKept() {
        let lines = [line("أرز", 0), line("سكر", -2), line("صابون", 5), line("شاي", 0)]
        let done = StockEngine.finished(lines)
        XCTAssertEqual(done.map(\.name), ["أرز", "سكر", "شاي"],
                       "الأصناف اللي خلصت كلها لازم تفضل معروفة، مش أول واحد بس")
    }
}
