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

    /// The shares add up to the meal to the piastre: every eater pays the per-head figure but the
    /// last, who takes the odd piastres, so the mess never collects a piastre it did not spend.
    func testTheSharesAddUpToTheMealToThePiastre() throws {
        for json in cases {
            let m = try meal(json)
            let parts = MealEngine.split(m)
            let eaters = parts.heads.reduce(0.0) { $0 + $1 }
            let guests = MealEngine.guestCost(m)
            if m.sub {
                XCTAssertEqual(eaters, 0, accuracy: 0.0001, "a supported meal costs the officers nothing")
                XCTAssertEqual(guests, 0, accuracy: 0.0001, "and its guests cost the officers nothing")
            } else {
                XCTAssertEqual((eaters + guests) * 100, (MealEngine.foodCost(m) * 100).rounded(), accuracy: 0.001,
                               "meal \(m.id): the shares plus the guests are the meal to the piastre")
            }
        }
    }

    /// 320 over three eaters is 106.66, 106.66 and 106.68: 106.67 each would collect 320.01, and
    /// the odd piastres go to the last officer, the same way every other split in the app does.
    func testTheOddPiastreLandsOnTheLastEater() throws {
        let m = try meal(#"{"id":"a","date":"2026-12-15","t":"l","name":"غدا","total":320,"eaters":["o1","o2","o3"]}"#)
        let parts = MealEngine.split(m)
        XCTAssertEqual(parts.heads.count, 3)
        XCTAssertEqual(parts.heads[0], 106.66, accuracy: 0.0001)
        XCTAssertEqual(parts.heads[1], 106.66, accuracy: 0.0001)
        XCTAssertEqual(parts.heads[2], 106.68, accuracy: 0.0001, "the last eater takes the odd piastres")
        XCTAssertEqual(parts.heads.reduce(0.0) { $0 + $1 }, 320, accuracy: 0.0001, "and the shares are the meal, not 320.01")
        XCTAssertEqual(MealEngine.share(m, for: "o1"), 106.66, accuracy: 0.0001)
        XCTAssertEqual(MealEngine.share(m, for: "o3"), 106.68, accuracy: 0.0001)
        XCTAssertEqual(MealEngine.share(m, for: "nobody"), 0, accuracy: 0.0001)
        XCTAssertEqual(MealEngine.perPortion(m), 106.66, accuracy: 0.0001, "the printed per-head figure")
    }

    /// A guest pays the same per-head figure, and a meal with guests still adds up exactly.
    func testGuestsPayThePerHeadFigureAndTheMealStillAddsUp() throws {
        let m = try meal(#"{"id":"b","date":"2026-12-15","t":"l","name":"غدا","total":320,"eaters":["o1","o2","o3"],"g":{"n":2,"mode":"c"}}"#)
        let parts = MealEngine.split(m)
        // 32,000 piastres over 5 portions is 64.00 each, nothing left over
        XCTAssertEqual(parts.heads, [64, 64, 64])
        XCTAssertEqual(MealEngine.guestCost(m), 128, accuracy: 0.0001)
        XCTAssertEqual(parts.heads.reduce(0.0) { $0 + $1 } + MealEngine.guestCost(m), 320, accuracy: 0.0001)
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
        // the per-head figure is the floored share of the food: 9,250 piastres over 7 portions
        // is 1,321.43, so 13.21 each and the odd piastres on the last eater
        XCTAssertEqual(MealEngine.perPortion(withGas), 13.21, accuracy: 0.001)
        let parts = MealEngine.split(withGas)
        let eaters = parts.heads.reduce(0.0) { $0 + $1 }
        XCTAssertEqual((eaters + MealEngine.guestCost(withGas)) * 100,
                       (MealEngine.foodCost(withGas) * 100).rounded(), accuracy: 0.001,
                       "and the parts are the food to the piastre, the gas excluded")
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

    func testSummaryAverageIsFoodAndGasOverPortions() throws {
        let doc = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"meals":[\(cases.joined(separator: ","))]}
        """.utf8))
        let s = MealEngine.summary(doc)
        XCTAssertEqual(s.count, 5)
        XCTAssertEqual(s.cost, 100 + 32.5 + 92.5 + 42.5 + 17.5, accuracy: 0.001)
        XCTAssertEqual(s.gas, 17.53, accuracy: 0.001)
        XCTAssertEqual(s.portions, 6 + 8 + 7 + 8 + 7, accuracy: 0.001)
        // what a head carries: the row adds the gas share to the food share, so the header's
        // «متوسط الفرد» is (food + gas) ÷ portions. 285 + 17.53 = 302.53 over 36 portions.
        XCTAssertEqual(s.average, (s.cost + s.gas) / s.portions, accuracy: 0.001)
        XCTAssertEqual(s.average, 302.53 / 36, accuracy: 0.001)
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
                // the per-head figure is the floored share, so the parts are the food to the
                // piastre with the remainder on the last eater. perHead × portions is not the
                // food any more, and it is not meant to be: 13.21 × 7 is 92.47 against 92.50.
                XCTAssertEqual(row.perHead,
                               MealEngine.perHead(total: row.food, units: row.portions),
                               accuracy: 0.001, "\(row.meal.id): the floored share")
                let parts = MealEngine.split(row.meal)
                let eaters = parts.heads.reduce(0.0) { $0 + $1 }
                XCTAssertEqual((eaters + MealEngine.guestCost(row.meal)) * 100,
                               (row.food * 100).rounded(), accuracy: 0.001,
                               "\(row.meal.id): the shares plus the guests are the food")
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
