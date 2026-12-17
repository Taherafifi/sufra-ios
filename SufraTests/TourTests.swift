import XCTest
@testable import Sufra

/// جولة سريعة: the five steps of the first week, in the order the web app walks them, and the flag
/// that decides whether الرئيسية still offers it.
final class TourTests: XCTestCase {

    /// Five steps, in order, each with its own screen and its own words.
    func testTheTourIsFiveStepsInOrder() {
        XCTAssertEqual(TourEngine.steps.map(\.id), [0, 1, 2, 3, 4])
        XCTAssertEqual(TourEngine.steps.map(\.place),
                       [.officers, .purchases, .meals, .collection, .monthClose])
        for step in TourEngine.steps {
            XCTAssertFalse(step.title.isEmpty, "\(step.id)")
            XCTAssertFalse(step.body.isEmpty, "\(step.id)")
            XCTAssertFalse(step.action.isEmpty, "\(step.id)")
        }
    }

    /// The heading counts the step, and an index from a stale screen reads the last step instead of
    /// running off the end.
    func testTheHeadingAndAStaleIndex() {
        XCTAssertEqual(TourEngine.heading(0), "جولة سريعة (1/5)")
        XCTAssertEqual(TourEngine.heading(4), "جولة سريعة (5/5)")
        XCTAssertEqual(TourEngine.step(99).id, 4)
        XCTAssertEqual(TourEngine.step(-3).id, 0)
    }

    /// It is offered until he finishes or skips it, and الدليل can put it back.
    func testTheTourIsOfferedOnce() throws {
        let suite = try XCTUnwrap(UserDefaults(suiteName: "sufra.tour.tests"))
        suite.removePersistentDomain(forName: "sufra.tour.tests")
        XCTAssertFalse(TourEngine.done(suite))

        TourEngine.finish(suite)
        XCTAssertTrue(TourEngine.done(suite))

        TourEngine.restart(suite)
        XCTAssertFalse(TourEngine.done(suite))
        suite.removePersistentDomain(forName: "sufra.tour.tests")
    }
}
