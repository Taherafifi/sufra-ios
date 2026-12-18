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
}
