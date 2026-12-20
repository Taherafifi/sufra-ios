import XCTest
@testable import Sufra

/// كاش الضيوف في الوجبة المدعومة: بيتحسب مرة واحدة، في الخزنة، ومش بيتوزّع على الضباط كمان.
final class MoneyGuestCashTests: XCTestCase {

    private func meal(_ json: String) throws -> Meal {
        try JSONDecoder().decode(Meal.self, from: Data(json.utf8))
    }

    func testCashGuestsAtASubsidisedMealPayTheirOwnShare() throws {
        let m = try meal("""
        {"id":"m1","date":"2026-12-10","t":"l","name":"وليمة","total":600,"sub":true,
         "eaters":["o1","o2","o3","o4"],
         "g":{"n":2,"mode":"c","who":"ضيوف الميس"}}
        """)
        XCTAssertEqual(MealEngine.guestCashShare(m), 200, accuracy: 0.005)
        XCTAssertEqual(m.total - MealEngine.guestCashShare(m), 400, accuracy: 0.005)
    }

    func testGuestsWhoDoNotPayCashLeaveTheWholeMealOnTheBattalion() throws {
        let hosted = try meal("""
        {"id":"m2","date":"2026-12-10","t":"l","name":"وليمة","total":600,"sub":true,
         "eaters":["o1","o2","o3","o4"],"g":{"n":2,"mode":"o","host":"o1","who":""}}
        """)
        XCTAssertEqual(MealEngine.guestCashShare(hosted), 0, accuracy: 1e-9)
        XCTAssertEqual(hosted.total - MealEngine.guestCashShare(hosted), 600, accuracy: 1e-9)
    }

    func testAnOrdinaryMealIsUntouched() throws {
        let ordinary = try meal("""
        {"id":"m3","date":"2026-12-10","t":"l","name":"غدا","total":600,
         "eaters":["o1","o2","o3","o4"],"g":{"n":2,"mode":"c","who":""}}
        """)
        XCTAssertEqual(MealEngine.guestCashShare(ordinary), 0, accuracy: 1e-9)
        XCTAssertEqual(MealEngine.guestCost(ordinary), 200, accuracy: 0.005)
    }

    /// The gap the monitor raised: the drawer counted the guest's share and the book counted zero.
    func testTheGuestCashAtASubsidisedMealReachesTheBook() throws {
        func doc(_ guest: String) throws -> BattalionData {
            try JSONDecoder().decode(BattalionData.self, from: Data("""
            {"per":3,"perStart":"2026-12-10","cash0":0,"fee":100,
             "officers":[{"id":"o1","name":"أحمد"},{"id":"o2","name":"محمود"}],
             "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"وليمة","total":900,"sub":true,
                       "eaters":["o1","o2"]\(guest)}]}
            """.utf8))
        }
        let withGuest = try doc(#", "g":{"n":1,"mode":"c","who":"ضيف"}"#)
        XCTAssertEqual(MealEngine.guestCashShare(withGuest.meals[0]), 300, accuracy: 0.005)
        XCTAssertEqual(FinanceEngine.cash(withGuest), 300, accuracy: 0.005)
        XCTAssertEqual(FinanceEngine.ledgerRows(withGuest, today: "2026-12-10").last?.bal ?? -1, 300,
                       accuracy: 0.005, "the book shows the guest's cash, not zero")
        let noGuest = try doc("")
        XCTAssertEqual(FinanceEngine.cash(noGuest), 0, accuracy: 0.005)
        XCTAssertEqual(FinanceEngine.ledgerRows(noGuest, today: "2026-12-10").last?.bal ?? -1, 0,
                       accuracy: 0.005)
    }
}
