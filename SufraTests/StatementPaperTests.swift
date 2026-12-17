import XCTest
import UIKit
@testable import Sufra

/// الكشف على الورق: the table has to add up, the day has to be named, and a page has to know
/// whether it is one of one or one of two.
final class StatementPaperTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let fixture = """
    {"per":3,"fee":100,"cash0":1000,
     "officers":[{"id":"o1","name":"محمود","ph":"01001234567"},{"id":"o2","name":"سيد","ph":"0100"}],
     "meals":[{"id":"m1","date":"2026-12-15","t":"l","name":"غدا","total":600,
               "eaters":["o1","o2"],"g":{"n":2,"mode":"o","host":"o1"}},
              {"id":"m2","date":"2026-12-06","t":"b","name":"فطار","total":120,
               "eaters":["o1","o2"]}]}
    """

    /// The column at the foot of the meal table is the sum of the rows above it, and it is also
    /// what «أكله» says: a table whose column disagrees with the figure it prints is worse than no
    /// table at all.
    func testTheMealColumnAddsUpToWhatHeAte() throws {
        let d = try doc(fixture)
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        let table = StatementEngine.mealTable(StatementEngine.meals(d, officerID: "o1"))
        XCTAssertEqual(table.total, row.own, accuracy: 0.01)
        XCTAssertEqual(table.rows.reduce(0.0) { $0 + $1.amount }, table.total, accuracy: 0.01)
    }

    /// The day column is the day the meal was eaten, computed from the stored date rather than
    /// trusted from memory: 2026-12-15 is a Tuesday, 2026-12-06 a Sunday.
    func testTheDayColumnNamesTheDayTheMealWasEaten() {
        XCTAssertEqual(StatementEngine.weekDay("2026-12-15"), "التلات")
        XCTAssertEqual(StatementEngine.weekDay("2026-12-06"), "الأحد")
        XCTAssertEqual(StatementEngine.weekDay("مش تاريخ"), "")
    }

    private func paper(_ d: BattalionData, meals extra: [StatementEngine.MealLine] = [])
        throws -> [StatementEngine.Piece] {
        let row = try XCTUnwrap(BalanceEngine.accounts(d).rows.first { $0.officerID == "o1" })
        let meals = StatementEngine.meals(d, officerID: "o1") + extra
        return StatementEngine.sheet(name: row.name, phone: "01001234567", row: row,
                                     meals: meals, periodFrom: "2026-12-01")
    }

    private func used(_ page: [StatementEngine.Piece]) -> CGFloat {
        page.reduce(0) { $0 + StatementEngine.height($1) }
    }

    private func isRow(_ piece: StatementEngine.Piece) -> Bool {
        if case .row = piece { return true }
        return false
    }

    private func endsOnATitle(_ page: [StatementEngine.Piece]) -> Bool {
        guard let last = page.last else { return false }
        switch last {
        case .section, .tableHeader: return true
        default: return false
        }
    }

    /// A statement that fits is one page: nothing spills to a second sheet unless it has to.
    func testAShortStatementIsOnePage() throws {
        let pages = StatementEngine.paginate(try paper(doc(fixture)))
        XCTAssertEqual(pages.count, 1)
    }

    /// And a long one breaks where it should: no page over the content height, and no page
    /// ending on a section title or a table header with nothing under it.
    func testALongStatementBreaksWithoutOrphanedTitles() throws {
        let many = (1...40).map { index in
            StatementEngine.MealLine(date: "2026-12-01", name: "وجبة \(index)", amount: 10)
        }
        let pages = StatementEngine.paginate(try paper(doc(fixture), meals: many))
        XCTAssertGreaterThan(pages.count, 1)
        for page in pages {
            XCTAssertLessThanOrEqual(used(page), StatementEngine.contentHeight)
            XCTAssertFalse(endsOnATitle(page), "a page ended on a title with no row under it")
        }
        // every row is drawn exactly once, whatever the page breaks did
        let sheet = try paper(doc(fixture), meals: many)
        let rowsOnSheet = sheet.filter(isRow).count
        let rowsOnPaper = pages.flatMap { $0 }.filter(isRow).count
        XCTAssertEqual(rowsOnPaper, rowsOnSheet)
        // and a table that runs on keeps its column headers
        XCTAssertTrue(pages[1].first.map { piece in
            if case .tableHeader = piece { return true }
            return false
        } ?? false, "page 2 starts with no column headers")
    }
}
