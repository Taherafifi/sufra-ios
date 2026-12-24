import XCTest
@testable import Sufra

/// تعديل وجبة: an edit moves other officers' money, so the money side is what these tests pin. A
/// changed amount moves exactly the difference, a changed set of eaters moves each officer's share,
/// and an edit that cannot keep the gas shares true is refused and changes nothing.
final class MealEditTests: XCTestCase {

    /// The eaters go into the row in the officers' own order, so the odd piastre MealEngine.split
    /// gives the last eater lands on the same man whoever wrote the meal.
    func testTheEatersAreWrittenInTheRollsOwnOrder() throws {
        let d = try doc("""
        {"per":3,"officers":[{"id":"o1","name":"أ"},{"id":"o2","name":"ب"},{"id":"o3","name":"ج"}]}
        """)
        XCTAssertEqual(MealWriter.ordered(["o3", "o1", "o2"], officers: d.officers),
                       ["o1", "o2", "o3"])
        XCTAssertEqual(MealWriter.ordered(["o9", "o2"], officers: d.officers), ["o2", "o9"],
                       "an eater who is not on the roll keeps his place at the end")
    }

    private let fixture = """
    {
      "per": 3,
      "officers": [{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}],
      "gasCylinders": [{"id":"g1","closed":false,"waiting":false,"remainingCents":9000,
                        "costCents":20000,"source":"b"}],
      "meals": [
        {"id":"m1","date":"2026-12-15","t":"l","name":"غدا الضباط","total":900,
         "eaters":["o1","o2","o3"],"ings":[{"n":"لحمة","s":"b","use":3,"p":300}]},
        {"id":"m2","date":"2026-12-14","t":"d","name":"عشا","total":300,
         "eaters":["o1","o2"],"ings":[{"n":"جبنة","s":"b","use":1,"p":300}]}
      ]
    }
    """

    /// A meal that carried gas can be deleted: its share goes back to its own cylinder, which opens
    /// again so the value is an asset in the open period, and the month the charge came from keeps
    /// its record — the label it is named by is the document's own.
    func testGivingAMealsGasBackReopensItsCylinder() throws {
        var raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(gassy.utf8)) as? [String: Any])
        let before = try doc(raw)
        let meal = try XCTUnwrap(before.meals.first { $0.id == "m1" })
        let cents = try XCTUnwrap(meal.gasCents)
        var cylinders = raw["gasCylinders"] as? [[String: Any]] ?? []
        cylinders[0]["closed"] = true
        cylinders[0]["settledPeriod"] = 3
        raw["gasCylinders"] = cylinders
        raw["months"] = [["per": 3, "label": "ديسمبر"]]

        let after = try doc(try XCTUnwrap(MealEdit.gasGivenBack(raw, cylinderID: "g1", cents: cents)))
        let cylinder = try XCTUnwrap(after.gasCylinders.first { $0.id == "g1" })
        XCTAssertEqual(cylinder.remainingCents, 9000 + cents, accuracy: 0.001,
                       "the share is back on its own cylinder")
        XCTAssertFalse(cylinder.closed, "and it opens again, so the value counts as an asset")
        XCTAssertFalse(cylinder.waiting, "nothing else is in use")
        XCTAssertEqual(MealEdit.monthName(raw, per: 3), "ديسمبر")
        XCTAssertEqual(MealEdit.monthName(raw, per: 7), "شهر 7")
    }

    /// A meal's gas can be given back to its cylinder: the charge comes off the meal and the
    /// cylinder is made whole, which is the way out of a wrong allocation.
    func testGasCanBeGivenBackToItsCylinder() throws {
        let before = try doc(gassy)
        let meal = try XCTUnwrap(before.meals.first { $0.id == "m1" })
        XCTAssertTrue(MealEdit.hasGas(meal))

        let raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(gassy.utf8)) as? [String: Any])
        let after = try doc(try XCTUnwrap(MealEdit.gasReversed(raw, mealID: "m1")))

        let cylinderBefore = try XCTUnwrap(before.gasCylinders.first { $0.id == "g1" })
        let cylinderAfter = try XCTUnwrap(after.gasCylinders.first { $0.id == "g1" })
        XCTAssertEqual(cylinderAfter.remainingCents - cylinderBefore.remainingCents, 1000,
                       accuracy: 0.001, "the 1000 piastres the meal held go back")
        let reversed = try XCTUnwrap(after.meals.first { $0.id == "m1" })
        XCTAssertNil(reversed.gasCents, "no gas left on the meal")
        XCTAssertTrue(reversed.gasCylinder.isEmpty)
        XCTAssertFalse(MealEdit.hasGas(reversed))
        XCTAssertNil(MealEdit.problem(existing: reversed, gasCents: 0, eaters: reversed.eaters),
                     "and the edit that was refused is now allowed")
    }

    /// Giving gas back never reopens a finished cylinder while another one is in use: two live
    /// cylinders would both be drawn from.
    func testAFinishedCylinderStaysClosedWhileAnotherIsLive() throws {
        let live: [[String: Any]] = [["id": "g1", "closed": true],
                                     ["id": "g2", "closed": false, "waiting": false]]
        XCTAssertTrue(MealEdit.anotherActive(live, besides: "g1"))
        XCTAssertFalse(MealEdit.anotherActive([["id": "g1", "closed": true]], besides: "g1"))
    }

    private let gassy = """
    {
      "per": 3,
      "officers": [{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}],
      "gasCylinders": [{"id":"g1","closed":false,"waiting":false,"remainingCents":9000,
                        "costCents":20000,"source":"b"}],
      "meals": [
        {"id":"m1","date":"2026-12-15","t":"l","name":"غدا الضباط","total":900,
         "eaters":["o1","o2","o3"],"gasCents":1000,"gasCylinder":"g1",
         "gasShares":[{"id":"o1","cents":334},{"id":"o2","cents":333},{"id":"o3","cents":333}],
         "ings":[{"n":"لحمة","s":"b","use":3,"p":300}]}
      ]
    }
    """

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// The engines hand back a document, not JSON text: decode it the way the app does.
    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    private func meal(_ json: String, id: String) throws -> Meal {
        try XCTUnwrap(try doc(json).meals.first { $0.id == id })
    }

    private func own(_ doc: BattalionData, _ officerID: String) -> Double {
        BalanceEngine.accounts(doc).rows.first { $0.officerID == officerID }?.own ?? 0
    }

    private func draft(_ meal: Meal, lines: [(String, String, String)], eaters: [String]) -> MealDraft {
        var draft = MealDraft(meal: meal)
        draft.eaters = Set(eaters)
        draft.lines = lines.map { line in
            var row = MealDraft.Line()
            row.n = line.0
            row.q = line.1
            row.p = line.2
            return row
        }
        draft.flatTotal = ""
        return draft
    }

    private func edited(_ json: String, mealID: String, draft: MealDraft,
                        gasCents: Int = 0, cylinderID: String = "",
                        shares: [[String: Any]] = []) throws -> BattalionData {
        let before = try doc(json)
        let existing = try meal(json, id: mealID)
        let rawDoc = try raw(json)
        let base = try XCTUnwrap((rawDoc["meals"] as? [[String: Any]])?
            .first { (($0["id"] as? String) ?? "") == mealID })
        let row = MealWriter.row(draft: draft, officers: before.officers, per: before.per,
                                 id: mealID, at: 0, today: "2026-12-15",
                                 gasCents: gasCents, gasCylinderID: cylinderID,
                                 gasShares: shares, base: base)
        let delta = MealEdit.gasDelta(existing: existing, gasCents: gasCents)
        let after = try XCTUnwrap(MealEdit.applied(rawDoc, row: row, cylinderID: cylinderID, gasDelta: delta))
        return try JSONDecoder().decode(BattalionData.self,
                                        from: JSONSerialization.data(withJSONObject: after))
    }

    /// A meal booked in an older period is refused: the edit would write this period onto the row
    /// and re-book the meal, and its money would move into this month with it.
    func testAMealFromAnOlderPeriodIsRefused() throws {
        let old = """
        {
          "per": 3,
          "officers": [{"id":"o1","name":"محمود"}],
          "meals": [
            {"id":"m9","date":"2026-11-20","t":"l","name":"غدا قديم","total":100,"p":2,
             "eaters":["o1"],"ings":[{"n":"جبنة","s":"b","use":1,"p":100}]}
          ]
        }
        """
        let existing = try meal(old, id: "m9")
        let problem = try XCTUnwrap(MealEdit.periodProblem(existing: existing, currentPeriod: 3))
        XCTAssertTrue(problem.contains(NumberText.plain(existing.per)),
                      "the refusal names the period the meal is booked in")
        XCTAssertNil(MealEdit.periodProblem(existing: existing, currentPeriod: 2),
                     "in its own period the meal can be edited")
    }

    /// A meal written before periods were recorded carries none, so nothing is re-booked and the edit
    /// is not refused.
    func testAMealWithNoPeriodOnItIsNotRefused() throws {
        let unmarked = """
        { "per": 3,
          "officers": [{"id":"o1","name":"محمود"}],
          "meals": [{"id":"m8","date":"2026-11-20","t":"l","name":"x","total":100,"eaters":["o1"]}] }
        """
        XCTAssertNil(MealEdit.periodProblem(existing: try meal(unmarked, id: "m8"), currentPeriod: 3))
    }

    /// A bigger meal moves exactly the difference, split the way the meal rule splits it.
    func testAnEditThatChangesTheAmountMovesExactlyTheDifference() throws {
        let before = try doc(fixture)
        let existing = try meal(fixture, id: "m1")
        // 900 becomes 1200: the same three men, each carrying 100 more
        let after = try edited(fixture, mealID: "m1",
                               draft: draft(existing, lines: [("لحمة", "3", "400")],
                                            eaters: ["o1", "o2", "o3"]))

        XCTAssertEqual(MealEngine.split(existing).heads, [300, 300, 300])
        let editedMeal = try XCTUnwrap(after.meals.first { $0.id == "m1" })
        XCTAssertEqual(MealEngine.split(editedMeal).heads, [400, 400, 400])

        for officer in ["o1", "o2", "o3"] {
            XCTAssertEqual(own(after, officer) - own(before, officer), 100, accuracy: 0.001,
                           "\(officer)'s share should move by exactly the difference")
        }
        // the other meal and the officers' other figures are untouched
        XCTAssertEqual(own(after, "o1") - own(before, "o1") + own(after, "o2") - own(before, "o2")
                       + own(after, "o3") - own(before, "o3"), 300, accuracy: 0.001)
        XCTAssertEqual(after.meals.count, before.meals.count)
        XCTAssertEqual(try XCTUnwrap(after.meals.first { $0.id == "m2" }).total, 300, accuracy: 0.001)
    }

    /// Dropping a man from the meal takes his share off him and hands it to the men still on it.
    func testAnEditThatChangesTheEatersMovesEachOfficersShare() throws {
        let before = try doc(fixture)
        let existing = try meal(fixture, id: "m1")
        let after = try edited(fixture, mealID: "m1",
                               draft: draft(existing, lines: [("لحمة", "3", "300")],
                                            eaters: ["o1", "o2"]))

        let editedMeal = try XCTUnwrap(after.meals.first { $0.id == "m1" })
        XCTAssertEqual(MealEngine.split(editedMeal).heads, [450, 450])

        XCTAssertEqual(own(after, "o1") - own(before, "o1"), 150, accuracy: 0.001)
        XCTAssertEqual(own(after, "o2") - own(before, "o2"), 150, accuracy: 0.001)
        XCTAssertEqual(own(after, "o3") - own(before, "o3"), -300, accuracy: 0.001)
        XCTAssertEqual(editedMeal.eaters, ["o1", "o2"])
    }

    /// A meal whose gas was already distributed cannot lose a man: his gas share would be left on
    /// nobody. The refusal says what to do first.
    func testChangingTheEatersAfterTheGasWasDistributedIsRefused() throws {
        let existing = try meal(gassy, id: "m1")
        let problem = MealEdit.problem(existing: existing, gasCents: 1000, eaters: ["o1", "o2"])
        XCTAssertNotNil(problem)
        XCTAssertTrue(problem?.contains("غاز") ?? false)
    }

    /// Taking the gas off a meal that already distributed it would leave the shares pointing at
    /// nothing, so it is refused too.
    func testRemovingGasFromADistributedMealIsRefused() throws {
        let existing = try meal(gassy, id: "m1")
        XCTAssertNotNil(MealEdit.problem(existing: existing, gasCents: 0,
                                         eaters: ["o1", "o2", "o3"]))
        // the same meal with its gas left alone is a fine edit
        XCTAssertNil(MealEdit.problem(existing: existing, gasCents: 1000,
                                      eaters: ["o1", "o2", "o3"]))
    }

    /// A meal with no gas on it can take some, but only over men who ate it.
    func testGasOnAMealWithNobodyToSplitItOverIsRefused() throws {
        let existing = try meal(fixture, id: "m1")
        XCTAssertNotNil(MealEdit.problem(existing: existing, gasCents: 500, eaters: []))
        XCTAssertNil(MealEdit.problem(existing: existing, gasCents: 500, eaters: ["o1"]))
    }

    /// More gas on the same eaters: the shares are re-split over the new amount and the cylinder
    /// gives up exactly the difference, not the whole amount again.
    func testMoreGasIsSplitAgainAndTheCylinderMovesByTheDifferenceOnly() throws {
        let before = try doc(gassy)
        let existing = try meal(gassy, id: "m1")
        let shares = GasEngine.shares(cents: 1500, eaters: ["o1", "o2", "o3"])
            .map { ["id": $0.id, "cents": $0.cents] }
        let after = try edited(gassy, mealID: "m1",
                               draft: draft(existing, lines: [("لحمة", "3", "300")],
                                            eaters: ["o1", "o2", "o3"]),
                               gasCents: 1500, cylinderID: "g1", shares: shares)

        let editedMeal = try XCTUnwrap(after.meals.first { $0.id == "m1" })
        XCTAssertEqual(editedMeal.gasCents ?? 0, 1500, accuracy: 0.001)
        XCTAssertEqual(editedMeal.gasShares.map(\.cents).reduce(0, +), 1500, accuracy: 0.001)

        let cylinderBefore = try XCTUnwrap(before.gasCylinders.first { $0.id == "g1" })
        let cylinderAfter = try XCTUnwrap(after.gasCylinders.first { $0.id == "g1" })
        XCTAssertEqual(cylinderBefore.remainingCents - cylinderAfter.remainingCents, 500,
                       accuracy: 0.001)
        // and the meal's own cost did not move, so nobody's food share changed
        XCTAssertEqual(own(after, "o1"), own(before, "o1"), accuracy: 0.001)
    }

    /// An edit keeps the fields this build does not model, so a newer web field is not dropped.
    func testTheRowKeepsTheFieldsTheAppDoesNotModel() throws {
        let rawDoc = try raw(fixture)
        var meals = try XCTUnwrap(rawDoc["meals"] as? [[String: Any]])
        meals[0]["somethingNew"] = "من الويب"
        var docJSON = rawDoc
        docJSON["meals"] = meals

        let existing = try meal(fixture, id: "m1")
        let row = MealWriter.row(draft: draft(existing, lines: [("لحمة", "3", "400")],
                                              eaters: ["o1", "o2", "o3"]),
                                 officers: try doc(fixture).officers, per: 3, id: "m1",
                                 at: 0, today: "2026-12-15", gasCents: 0,
                                 gasCylinderID: "", gasShares: [], base: meals[0])
        let applied = try XCTUnwrap(MealEdit.applied(docJSON, row: row, cylinderID: "", gasDelta: 0))
        let after = try XCTUnwrap((applied["meals"] as? [[String: Any]])?
            .first { (($0["id"] as? String) ?? "") == "m1" })
        XCTAssertEqual(after["somethingNew"] as? String, "من الويب")
        XCTAssertEqual((after["total"] as? NSNumber)?.doubleValue ?? 0, 1200, accuracy: 0.001)
    }

    /// Nothing else in the document is touched by an edit of one meal.
    func testAnEditLeavesTheRestOfTheDocumentAlone() throws {
        let before = try raw(fixture)
        let existing = try meal(fixture, id: "m1")
        let row = MealWriter.row(draft: draft(existing, lines: [("لحمة", "3", "400")],
                                              eaters: ["o1", "o2", "o3"]),
                                 officers: try doc(fixture).officers, per: 3, id: "m1",
                                 at: 0, today: "2026-12-15", gasCents: 0,
                                 gasCylinderID: "", gasShares: [])
        let after = try XCTUnwrap(MealEdit.applied(before, row: row, cylinderID: "", gasDelta: 0))

        let mealsBefore = try XCTUnwrap(before["meals"] as? [[String: Any]])
        let mealsAfter = try XCTUnwrap(after["meals"] as? [[String: Any]])
        XCTAssertEqual(mealsAfter.count, mealsBefore.count)
        XCTAssertEqual((mealsAfter[1]["total"] as? NSNumber)?.doubleValue ?? 0, 300, accuracy: 0.001)
        XCTAssertEqual((after["officers"] as? [[String: Any]])?.count, 3)
    }

    // MARK: - بند ١: صف بلا معرّف

    private func meal(_ json: String) throws -> Meal {
        try JSONDecoder().decode(Meal.self, from: Data(json.utf8))
    }

    /// حذف وجبة بلا معرّف بيشيل **صف واحد** — مش كل الصفوف اللي من غير معرّف مع بعض.
    func testTakingOutAMealWithNoIdRemovesOneRowOnly() throws {
        var rows: [[String: Any]] = [
            ["name": "كبسة", "date": "2026-12-20", "t": "l", "total": 200.0],
            ["name": "فول", "date": "2026-12-20", "t": "b", "total": 50.0],
            ["name": "كبسة", "date": "2026-12-20", "t": "l", "total": 200.0],
        ]
        let target = try meal("""
        {"date":"2026-12-20","t":"l","name":"كبسة","total":200}
        """)

        let taken = MealEdit.takeOutRow(&rows, meal: target)

        XCTAssertNotNil(taken, "الصف ما اتشالش")
        XCTAssertEqual(rows.count, 2, "الحذف مسح أكتر من صف")
        XCTAssertEqual(rows.compactMap { $0["name"] as? String }, ["فول", "كبسة"],
                       "الصف اللي اتشال هو الأول المطابق بس")
    }

    /// وجبة بمعرّف بتتشال بمعرّفها، حتى لو فيه صف تاني بنفس الاسم والرقم.
    func testTakingOutAMealWithAnIdUsesTheIdOnly() throws {
        var rows: [[String: Any]] = [
            ["id": "m1", "name": "كبسة", "date": "2026-12-20", "t": "l", "total": 200.0],
            ["id": "m2", "name": "كبسة", "date": "2026-12-20", "t": "l", "total": 200.0],
        ]
        let target = try meal("""
        {"id":"m2","date":"2026-12-20","t":"l","name":"كبسة","total":200}
        """)

        let taken = MealEdit.takeOutRow(&rows, meal: target)

        XCTAssertEqual(taken?["id"] as? String, "m2")
        XCTAssertEqual(rows.compactMap { $0["id"] as? String }, ["m1"])
    }

    /// مفيش صف مطابق: مفيش حذف ومفيش nil وهمي — السطور زي ما هي.
    func testTakingOutAMealThatIsNotThereChangesNothing() throws {
        var rows: [[String: Any]] = [
            ["name": "فول", "date": "2026-12-20", "t": "b", "total": 50.0],
        ]
        let target = try meal("""
        {"date":"2026-12-20","t":"l","name":"كبسة","total":200}
        """)

        XCTAssertNil(MealEdit.takeOutRow(&rows, meal: target))
        XCTAssertEqual(rows.count, 1)
    }
}
