import XCTest
@testable import Sufra

/// The meal rule, tested as a property rather than against copied numbers:
/// per-portion × portions must equal the food cost, for every meal, always.
/// Gas is never inside that figure, and a supported meal costs the officers zero.
final class MealRuleTests: XCTestCase {

    private func meal(_ json: String) throws -> Meal {
        try JSONDecoder().decode(Meal.self, from: Data(json.utf8))
    }

    /// The five shapes that showed wrong figures on the live screen: plain meals,
    /// a meal with gas, guests paying cash, a supported meal.
    private let cases: [String] = [
        #"{"id":"a","date":"2026-12-15","t":"l","name":"غدا","total":100,"eaters":["o1","o2","o3","o4","o5","o6"]}"#,
        #"{"id":"b","date":"2026-12-15","t":"l","name":"غدا ضيوف","total":32.5,"eaters":["o1","o2","o3","o4","o5","o6"],"g":{"n":2,"mode":"c"}}"#,
        #"{"id":"c","date":"2026-12-15","t":"l","name":"بغاز","total":92.5,"eaters":["o1","o2","o3","o4","o5"],"g":{"n":2,"mode":"f"},"gasCents":1753}"#,
        #"{"id":"d","date":"2026-12-15","t":"l","name":"على المضيف","total":42.5,"eaters":["o1","o2","o3","o4","o5","o6"],"g":{"n":2,"mode":"o","host":"o1"}}"#,
        #"{"id":"e","date":"2026-12-15","t":"l","name":"مدعومة","total":17.5,"sub":true,"eaters":["o1","o2","o3","o4","o5","o6"],"g":{"n":1,"mode":"f"}}"#
    ]

    func testPerPortionTimesPortionsIsTheFoodCost() throws {
        for json in cases {
            let m = try meal(json)
            let perPortion = MealEngine.perPortion(m)
            let portions = MealEngine.portions(m)
            if m.sub {
                XCTAssertEqual(perPortion, 0, "a supported meal costs the officers nothing")
            } else {
                XCTAssertEqual(perPortion * portions, MealEngine.foodCost(m), accuracy: 0.001,
                               "meal \(m.id): \(perPortion) × \(portions) must equal \(MealEngine.foodCost(m))")
            }
        }
    }

    func testPortionsCountEveryMouthIncludingEveryGuestKind() throws {
        // 6 officers + 2 guests, whatever the guests do
        for json in cases.dropLast() {
            let m = try meal(json)
            XCTAssertEqual(MealEngine.portions(m), Double(m.eaters.count) + (m.guest?.n ?? 0), accuracy: 0.001)
        }
        let supported = try meal(cases[4])
        XCTAssertEqual(MealEngine.portions(supported), 7, accuracy: 0.001)
    }

    func testGasIsNeverInsideThePerPortionFigure() throws {
        let withGas = try meal(cases[2])
        // food 92.5 over 7 portions, no matter that 17.53 of gas was charged to it
        XCTAssertEqual(MealEngine.foodCost(withGas), 92.5, accuracy: 0.001)
        XCTAssertEqual(MealEngine.gasCost(withGas), 17.53, accuracy: 0.001)
        XCTAssertEqual(MealEngine.perPortion(withGas), 92.5 / 7, accuracy: 0.001)
        XCTAssertEqual(MealEngine.total(withGas), 92.5 + 17.53, accuracy: 0.001)
    }

    func testGuestsAreSplitByWhoBearsTheirCost() throws {
        let cash = try meal(cases[1])
        let split1 = MealEngine.guestSplit(cash)
        XCTAssertEqual(split1.cash, 2 * MealEngine.perPortion(cash), accuracy: 0.001)
        XCTAssertEqual(split1.free, 0, accuracy: 0.001)
        XCTAssertEqual(split1.hosted, 0, accuracy: 0.001)

        let free = try meal(cases[2])
        XCTAssertEqual(MealEngine.guestSplit(free).free, 2 * MealEngine.perPortion(free), accuracy: 0.001)

        let hosted = try meal(cases[3])
        XCTAssertEqual(MealEngine.guestSplit(hosted).hosted, 2 * MealEngine.perPortion(hosted), accuracy: 0.001)

        // a supported meal charges nobody for its guests either
        let supported = try meal(cases[4])
        let none = MealEngine.guestSplit(supported)
        XCTAssertEqual(none.cash + none.free + none.hosted, 0, accuracy: 0.001)
    }

    func testSummaryAverageIsFoodOverPortions() throws {
        let doc = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"meals":[\(cases.joined(separator: ","))]}
        """.utf8))
        let s = MealEngine.summary(doc)
        XCTAssertEqual(s.count, 5)
        XCTAssertEqual(s.cost, 100 + 32.5 + 92.5 + 42.5 + 17.5, accuracy: 0.001)
        XCTAssertEqual(s.gas, 17.53, accuracy: 0.001)
        XCTAssertEqual(s.portions, 6 + 8 + 7 + 8 + 7, accuracy: 0.001)
        XCTAssertEqual(s.average, s.cost / s.portions, accuracy: 0.001)
    }

    /// The screen shows food, per-portion and gas as three separate figures, so a
    /// row can never mix a numerator from one with a denominator from another.
    func testRowsCarryTheThreeFiguresSeparately() throws {
        let doc = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"meals":[\(cases.joined(separator: ","))]}
        """.utf8))
        let rows = MealEngine.rows(doc)
        XCTAssertEqual(rows.count, 5)
        for row in rows {
            if row.meal.sub {
                XCTAssertEqual(row.perHead, 0, accuracy: 0.001)
            } else {
                XCTAssertEqual(row.perHead * row.portions, row.food, accuracy: 0.001)
            }
            XCTAssertEqual(row.total, row.food + row.gas, accuracy: 0.001)
        }
    }
    /// A supported meal is not free and it is not nobody's: the eaters pay nothing for it, and
    /// the Mays's cost is shared equally over every officer on the books. The form used to say
    /// «مش على الضباط», which is the opposite of what the accounts charge.
    func testASupportedMealIsSharedOverEveryOfficer() {
        var draft = MealDraft()
        draft.sub = true
        draft.flatTotal = "900"
        XCTAssertEqual(draft.total, 900, accuracy: 0.001)
        XCTAssertEqual(draft.perHead, 0, accuracy: 0.001, "the men who ate pay nothing for it")
        XCTAssertEqual(draft.subsidyEach(officers: 3), 300, accuracy: 0.001)
        XCTAssertEqual(draft.subsidyEach(officers: 0), 0, accuracy: 0.001)
    }

}
