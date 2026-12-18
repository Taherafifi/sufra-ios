import XCTest
@testable import Sufra

/// حد المخزون: a meal cannot cook more than the shelf holds.
///
/// A meal needing more than the shelf holds used to be written anyway and the shelf went negative,
/// or the excess was marked and shown. Neither is true: nothing moved, so nothing is recorded. The
/// figure has to be on the shelf first.
final class MealStockLimitTests: XCTestCase {

    /// ١٠ في المخزون و٣ في الصرف.
    private func doc() throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"d":"2026-12-01","p":3},
                 {"item":"سكر","unit":"كيلو","qty":5,"total":100,"paid":100,"d":"2026-12-01","p":3}],
         "iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":3,"p":3,"d":"2026-12-02"}]}
        """.utf8))
    }

    private func draft(_ lines: [(String, String, String)]) -> MealDraft {
        var d = MealDraft()
        d.eaters = ["o1"]
        d.lines = lines.map { tuple in
            var line = MealDraft.Line()
            line.n = tuple.0
            line.q = tuple.1
            line.p = tuple.2
            return line
        }
        return d
    }

    func testMoreThanTheShelfHoldsIsRefused() throws {
        let problem = MealWriter.stockProblem(try doc(), draft: draft([("أرز", "12", "32")]))
        XCTAssertEqual(problem, "«أرز»: محتاج 12 والمتاح 10 في المخزون — سجّل مشتريات أو سجّلها كمخزون الأول.")
    }

    /// Ten out of ten is a meal: it goes in and leaves the shelf at zero.
    func testExactlyWhatIsTherePasses() throws {
        XCTAssertNil(MealWriter.stockProblem(try doc(), draft: draft([("أرز", "10", "32")])))
    }

    /// Each shelf is counted on its own: the issued shelf holds three, whatever the store holds.
    func testTheIssuedShelfIsCountedOnItsOwn() throws {
        var d = draft([("أرز", "4", "0")])
        d.lines[0].s = "i"
        let problem = MealWriter.stockProblem(try doc(), draft: d)
        XCTAssertEqual(problem, "«أرز»: محتاج 4 والمتاح 3 في الصرف — سجّل مشتريات أو سجّلها كمخزون الأول.")

        var three = draft([("أرز", "3", "0")])
        three.lines[0].s = "i"
        XCTAssertNil(MealWriter.stockProblem(try doc(), draft: three))
    }

    /// Editing a meal adds back what that meal already took: the shelf shows seven because the meal
    /// already ate three, and keeping it at ten is fine — raising it to eleven is not.
    func testEditingAddsBackWhatTheMealAlreadyTook() throws {
        let json = """
        {"per":3,
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"d":"2026-12-01","p":3}],
         "meals":[{"id":"m1","date":"2026-12-10","name":"غدا","total":96,"eaters":["o1"],
                   "ings":[{"n":"أرز","s":"b","q":3,"p":32,"use":3}]}]}
        """
        let doc = try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
        let meal = try XCTUnwrap(doc.meals.first)
        XCTAssertEqual(MealEngine.shelf(doc, item: "أرز").store, 7, accuracy: 0.001)

        XCTAssertNil(MealWriter.stockProblem(doc, draft: draft([("أرز", "10", "32")]), replacing: meal))
        XCTAssertNotNil(MealWriter.stockProblem(doc, draft: draft([("أرز", "11", "32")]), replacing: meal))
    }

    func testAnEmptyDraftHasNoProblem() throws {
        XCTAssertNil(MealWriter.stockProblem(try doc(), draft: draft([])))
        XCTAssertNil(MealWriter.stockProblem(try doc(), draft: draft([("أرز", "0", "32")])))
        XCTAssertNil(MealWriter.stockProblem(try doc(), draft: draft([("", "99", "32")])))
    }

    /// The count writes its shortage as the waste row itself, so a shortage bigger than the shelf is
    /// nothing it can write.
    func testACountCannotWriteMoreWasteThanTheShelfHolds() {
        XCTAssertNil(StocktakeEngine.outcome(name: "أرز", current: 10, unitCost: 32, counted: -5,
                                             period: 3, source: .store))
    }
}
