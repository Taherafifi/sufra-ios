import XCTest
@testable import Sufra

/// وجبة محفوظة: a dish kept so it can be logged again without retyping it. The template holds the
/// dish, not the occasion: the ingredients, who ate, and the type travel; the date, the guests and
/// the gas do not. Saving a second meal with the same name replaces the first, which is the web
/// app's own rule in saveTmpl().
final class TemplateEngineTests: XCTestCase {

    private func meal(_ json: String) throws -> Meal {
        try JSONDecoder().decode(Meal.self, from: Data(json.utf8))
    }

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private let lunch = """
    {"id":"m1","date":"2026-12-15","t":"l","name":"غدا الضباط","total":900,"eaters":["o1","o2"],
     "g":{"n":2,"mode":"c","who":"ضيوف الميس"},"gasCents":450,"gasCylinder":"c1",
     "ings":[{"n":"لحمة","s":"b","use":2,"p":430},
             {"n":"أرز","s":"i","q":99,"p":32},
             {"n":"عيش","s":"b","use":1,"p":5,"b":"c"}]}
    """

    /// The template keeps each ingredient's name, quantity, price, kind and pieces flag, and the
    /// men it was cooked for.
    func testRowKeepsIngredientsAndEaters() throws {
        let row = TemplateEngine.row(from: try meal(lunch), id: "t1")
        XCTAssertEqual(row["id"] as? String, "t1")
        XCTAssertEqual(row["name"] as? String, "غدا الضباط")
        XCTAssertEqual(row["t"] as? String, "l")
        XCTAssertEqual(row["eaters"] as? [String], ["o1", "o2"])

        let ings = try XCTUnwrap(row["ings"] as? [[String: Any]])
        XCTAssertEqual(ings.count, 3)
        XCTAssertEqual(ings[0]["n"] as? String, "لحمة")
        XCTAssertEqual(ings[0]["s"] as? String, "b")
        XCTAssertEqual(ings[0]["use"] as? Double, 2)
        XCTAssertEqual(ings[0]["p"] as? Double, 430)
        XCTAssertEqual(ings[1]["s"] as? String, "i")
        XCTAssertEqual(ings[1]["q"] as? Double, 99)
        XCTAssertEqual(ings[2]["b"] as? String, "c")
    }

    /// A template is the dish, not the day: the date, the guests and the cylinder's gas stay with
    /// the meal.
    func testRowLeavesTheOccasionBehind() throws {
        let row = TemplateEngine.row(from: try meal(lunch), id: "t1")
        XCTAssertNil(row["date"])
        XCTAssertNil(row["g"])
        XCTAssertNil(row["gasCents"])
        XCTAssertNil(row["gasCylinder"])
        XCTAssertNil(row["total"])
    }

    /// Saving the same dish twice leaves one row, holding the newer meal's ingredients.
    func testSameNameReplacesTheSavedDish() throws {
        var doc = try raw("{\"tmpl\":[]}")
        doc = try XCTUnwrap(TemplateEngine.saved(doc, from: try meal(lunch), id: "t1"))
        let second = """
        {"id":"m9","date":"2026-12-20","t":"d","name":"غدا الضباط","total":700,"eaters":["o3"],
         "ings":[{"n":"فراخ","s":"b","use":3,"p":120}]}
        """
        doc = try XCTUnwrap(TemplateEngine.saved(doc, from: try meal(second), id: "t2"))

        let all = TemplateEngine.all(doc)
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all[0].id, "t2")
        XCTAssertEqual(all[0].type, "d")
        XCTAssertEqual(all[0].eaters, ["o3"])
        XCTAssertEqual(all[0].ings.count, 1)
        XCTAssertEqual(all[0].ings[0]["n"] as? String, "فراخ")
    }

    /// Two different dishes both stay.
    func testDifferentNamesBothStay() throws {
        var doc = try raw("{}")
        doc = try XCTUnwrap(TemplateEngine.saved(doc, from: try meal(lunch), id: "t1"))
        let dinner = """
        {"id":"m2","date":"2026-12-16","t":"d","name":"عشا","total":400,"eaters":["o1"],
         "ings":[{"n":"جبنة","s":"b","use":1,"p":90}]}
        """
        doc = try XCTUnwrap(TemplateEngine.saved(doc, from: try meal(dinner), id: "t2"))
        XCTAssertEqual(TemplateEngine.all(doc).map(\.name), ["غدا الضباط", "عشا"])
    }

    /// Deleting a saved dish removes that one row and leaves the rest.
    func testRemoveDropsOnlyThatDish() throws {
        var doc = try raw("{}")
        doc = try XCTUnwrap(TemplateEngine.saved(doc, from: try meal(lunch), id: "t1"))
        let dinner = """
        {"id":"m2","date":"2026-12-16","t":"d","name":"عشا","total":400,"eaters":["o1"],
         "ings":[{"n":"جبنة","s":"b","use":1,"p":90}]}
        """
        doc = try XCTUnwrap(TemplateEngine.saved(doc, from: try meal(dinner), id: "t2"))
        doc = try XCTUnwrap(TemplateEngine.removed(doc, id: "t1"))
        XCTAssertEqual(TemplateEngine.all(doc).map(\.id), ["t2"])
    }

    /// Opening a saved dish fills the form with the same figures the meal had, as the text the
    /// fields take.
    func testFieldsMapBackToTheForm() throws {
        let doc = try XCTUnwrap(TemplateEngine.saved(try raw("{}"), from: try meal(lunch), id: "t1"))
        let template = try XCTUnwrap(TemplateEngine.all(doc).first)
        let fields = TemplateEngine.fields(template)

        XCTAssertEqual(fields.name, "غدا الضباط")
        XCTAssertEqual(fields.type, "l")
        XCTAssertEqual(fields.eaters, ["o1", "o2"])
        XCTAssertEqual(fields.lines.count, 3)
        XCTAssertEqual(fields.lines[0].n, "لحمة")
        XCTAssertEqual(fields.lines[0].q, "2")
        XCTAssertEqual(fields.lines[0].p, "430")
        XCTAssertEqual(fields.lines[0].s, "b")
        XCTAssertFalse(fields.lines[0].pieces)
        // a row that carried a quantity but was never used still fills its quantity
        XCTAssertEqual(fields.lines[1].q, "99")
        XCTAssertEqual(fields.lines[1].s, "i")
        XCTAssertTrue(fields.lines[2].pieces)
    }

    /// A saved dish read back from the document holds its numbers as NSNumber, and it fills the
    /// form the same way.
    func testFieldsReadNumbersBackFromTheDocument() throws {
        let doc = try raw("""
        {"tmpl":[{"id":"t1","name":"عشا","t":"d","eaters":["o1"],
                  "ings":[{"n":"جبنة","s":"b","use":1.5,"p":90.25}]}]}
        """)
        let template = try XCTUnwrap(TemplateEngine.all(doc).first)
        let fields = TemplateEngine.fields(template)
        XCTAssertEqual(fields.lines[0].q, "1.5")
        XCTAssertEqual(fields.lines[0].p, "90.25")
    }

    /// A row with no name is not a dish he can open, so it never shows in the list.
    func testRowsWithoutANameAreSkipped() throws {
        let doc = try raw("""
        {"tmpl":[{"id":"t1","t":"l","ings":[]},{"id":"t2","name":"فطار","t":"b","ings":[]}]}
        """)
        XCTAssertEqual(TemplateEngine.all(doc).map(\.id), ["t2"])
    }
}
