import XCTest
@testable import Sufra

/// غاز الأنبوبة: the cylinder's consumed value goes onto the meals that burned it, and a meal's
/// gas goes onto the men who ate it. The plan is computed before anything is written, so every
/// refusal here is a refusal the screen shows instead of a wrong number in the document.
final class GasEngineTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// A cylinder holding 280.00, bought for 350.00, and three meals marked as using it plus one
    /// whose gas is already charged.
    private let fixture = """
    {"per":3,"perStart":"2026-12-01",
     "officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}],
     "gasCylinders":[{"id":"c1","closed":false,"remainingCents":28000,"costCents":35000,"percent":80}],
     "meals":[
       {"id":"m1","date":"2026-12-02","name":"فطار","total":100,"eaters":["o1","o2"],"gasCylinder":"c1"},
       {"id":"m2","date":"2026-12-03","name":"غدا","total":200,"eaters":["o1","o2","o3"],"gasCylinder":"c1"},
       {"id":"m3","date":"2026-12-04","name":"عشا","total":150,"eaters":["o3"],"gasCylinder":"c1"},
       {"id":"m4","date":"2026-12-05","name":"غدا تاني","total":120,"eaters":["o1"],
        "gasCents":500,"gasShares":[{"id":"o1","cents":500}],"gasCylinder":"c1"}
     ]}
    """

    // MARK: what waits for gas

    /// Only the meals marked for this cylinder and not yet charged, oldest first.
    func testOnlyUnchargedMealsOnThisCylinderWait() throws {
        let waiting = GasEngine.pending(try doc(fixture), cylinderID: "c1")
        XCTAssertEqual(waiting.map { $0.id }, ["m1", "m2", "m3"])
        XCTAssertEqual(waiting.map { $0.eaters.count }, [2, 3, 1])
    }

    // MARK: a cylinder waiting its turn

    private let twoCylinders = """
    {"per":3,"perStart":"2026-12-01",
     "officers":[{"id":"o1","name":"محمود"}],
     "gasCylinders":[{"id":"c1","closed":false,"waiting":false,"remainingCents":12000,"costCents":30000},
                     {"id":"c2","closed":false,"waiting":true,"remainingCents":30000,"costCents":30000}],
     "meals":[{"id":"m1","date":"2026-12-02","name":"فطار","total":100,"eaters":["o1"],"gasCylinder":"c2"}]}
    """

    /// The waiting one is the one the mess draws from, and it keeps its whole value.
    func testTheOpenCylinderIsTheOneInUseAndTheOtherWaits() throws {
        let d = try doc(twoCylinders)
        XCTAssertEqual(GasSource.active(d)?.id, "c1")
        XCTAssertEqual(GasSource.waiting(d).map { $0.id }, ["c2"])
        XCTAssertEqual(BalanceEngine.recon(d, stockValue: 0).gasRemaining, 420, accuracy: 0.001,
                       "both remainders are on ليّا: 120 and the waiting one's full 300")
    }

    /// Nothing comes out of a waiting cylinder, even if a meal is tagged with it.
    func testAWatingCylinderCannotBeDistributedFrom() throws {
        let plan = GasEngine.plan(try doc(twoCylinders), cylinderID: "c2", leftInCylinder: 200)
        XCTAssertFalse(plan.ok)
        XCTAssertTrue(plan.error.contains("مستنية"), plan.error)
    }

    /// Starting the waiting one is refused while another is open, in the web app's words.
    func testStartingTheWaitingOneIsRefusedWhileAnotherIsOpen() throws {
        let d = try doc(twoCylinders)
        XCTAssertEqual(GasEngine.activationProblem(d),
                       "فيه أنبوبة شغالة. اقفلها على الباقي اللي فيها الأول.")
        // and with nothing open it can be started
        let closed = try doc("""
        {"per":3,"gasCylinders":[{"id":"c1","closed":true,"remainingCents":0},
                                 {"id":"c2","closed":false,"waiting":true,"remainingCents":30000}]}
        """)
        XCTAssertNil(GasEngine.activationProblem(closed))
        XCTAssertNil(GasSource.active(closed), "it waits until it is started")
        XCTAssertEqual(GasSource.waiting(closed).map { $0.id }, ["c2"])
    }

    /// The swap needs both: an open one to park and a waiting one to start.
    func testTheSwapNeedsAnOpenCylinderAndAWaitingOne() throws {
        XCTAssertNil(GasEngine.swapProblem(try doc(twoCylinders)))
        let onlyOpen = try doc("""
        {"per":3,"gasCylinders":[{"id":"c1","closed":false,"remainingCents":12000}]}
        """)
        XCTAssertEqual(GasEngine.swapProblem(onlyOpen), "مفيش أنبوبة مستنية دورها.")
        let onlyWaiting = try doc("""
        {"per":3,"gasCylinders":[{"id":"c2","closed":false,"waiting":true,"remainingCents":30000}]}
        """)
        XCTAssertEqual(GasEngine.swapProblem(onlyWaiting), "مفيش أنبوبة شغالة تقفلها.")
    }

    // MARK: taking a distribution back

    private let distributed = """
    {"per":3,"perStart":"2026-12-01",
     "officers":[{"id":"o1","name":"محمود"}],
     "gasCylinders":[{"id":"c1","closed":false,"remainingCents":20000,"percent":57,"settledPeriod":3,
                      "lastAllocation":{"period":3,"remainingCents":28000,"percent":80,"mealIds":["m1"]}}],
     "meals":[{"id":"m1","date":"2026-12-02","total":100,"eaters":["o1"],"gasCylinder":"c1",
               "gasCents":8000,"gasShares":[{"id":"o1","cents":8000}]}]}
    """

    /// The distribution made in the open period can be taken back, and it says exactly what it
    /// would restore.
    func testADistributionIsReversibleWhileThePeriodIsOpen() throws {
        let rev = try XCTUnwrap(GasEngine.reverseCheck(try doc(distributed), cylinderID: "c1"))
        XCTAssertEqual(rev.cents, 8000, accuracy: 0.001, "80.00 taken off the cylinder")
        XCTAssertEqual(rev.remainingCents, 28000, accuracy: 0.001)
        XCTAssertEqual(rev.percent, 80, accuracy: 0.001)
        XCTAssertEqual(rev.mealIds, ["m1"])
    }

    /// Not once the month has been closed: the period has moved on from the distribution.
    func testADistributionFromAClosedMonthIsNotReversible() throws {
        let closed = distributed.replacingOccurrences(of: "\"per\":3,\"perStart\"",
                                                      with: "\"per\":4,\"perStart\"")
        XCTAssertNil(GasEngine.reverseCheck(try doc(closed), cylinderID: "c1"),
                     "the distribution belongs to period 3 and the document is on 4")
        // nor when the cylinder's own settlement is from another period
        let settled = distributed.replacingOccurrences(of: "\"settledPeriod\":3",
                                                       with: "\"settledPeriod\":2")
        XCTAssertNil(GasEngine.reverseCheck(try doc(settled), cylinderID: "c1"))
    }

    /// Not once another cylinder has been started, and not when a meal it charged has lost its gas.
    func testADistributionIsNotReversibleAfterAnotherCylinderOrAChangedMeal() throws {
        let newer = """
        {"per":3,"perStart":"2026-12-01",
         "officers":[{"id":"o1","name":"محمود"}],
         "gasCylinders":[{"id":"c1","closed":false,"remainingCents":20000,"percent":57,"settledPeriod":3,
                          "lastAllocation":{"period":3,"remainingCents":28000,"percent":80,"mealIds":["m1"]}},
                         {"id":"c2","closed":false,"remainingCents":30000,"percent":100}],
         "meals":[{"id":"m1","date":"2026-12-02","total":100,"eaters":["o1"],"gasCylinder":"c1",
                   "gasCents":8000,"gasShares":[{"id":"o1","cents":8000}]}]}
        """
        XCTAssertNil(GasEngine.reverseCheck(try doc(newer), cylinderID: "c1"),
                     "another cylinder is in use now")

        let changed = distributed.replacingOccurrences(of: "\"gasCents\":8000,", with: "")
        XCTAssertNil(GasEngine.reverseCheck(try doc(changed), cylinderID: "c1"),
                     "the meal no longer carries the gas the distribution put on it")
    }

    // MARK: the plan

    /// 280.00 in the cylinder and 200.00 left in it: 80.00 is charged to the three meals, a
    /// whole piastre at a time, 26.67 and 26.67 and 26.66, and the cylinder keeps 200.00.
    func testTheConsumedValueIsSpreadOverTheWaitingMeals() throws {
        let plan = GasEngine.plan(try doc(fixture), cylinderID: "c1", leftInCylinder: 200)
        XCTAssertTrue(plan.ok, plan.error)
        XCTAssertEqual(plan.costCents, 8000)
        XCTAssertEqual(plan.remainingCents, 20000)
        XCTAssertEqual(plan.meals, ["m1", "m2", "m3"])
        XCTAssertEqual(plan.cents(forMealAt: 0), 2667)
        XCTAssertEqual(plan.cents(forMealAt: 1), 2667)
        XCTAssertEqual(plan.cents(forMealAt: 2), 2666)
        XCTAssertEqual(plan.cents(forMealAt: 0) + plan.cents(forMealAt: 1) + plan.cents(forMealAt: 2),
                       plan.costCents, "the meals carry exactly what left the cylinder")
    }

    /// An empty cylinder puts everything it held onto the meals.
    func testAnEmptyCylinderChargesAllOfIt() throws {
        let plan = GasEngine.plan(try doc(fixture), cylinderID: "c1", leftInCylinder: 0)
        XCTAssertTrue(plan.ok, plan.error)
        XCTAssertEqual(plan.costCents, 28000)
        XCTAssertEqual(plan.remainingCents, 0)
    }

    /// More than the cylinder holds is refused, not clamped.
    func testMoreThanTheCylinderHoldsIsRefused() throws {
        let plan = GasEngine.plan(try doc(fixture), cylinderID: "c1", leftInCylinder: 300)
        XCTAssertFalse(plan.ok)
        XCTAssertTrue(plan.error.contains("280"), plan.error)
    }

    /// Saying the same figure that is already in the cylinder distributes nothing, and that is
    /// refused rather than written as a zero-charge distribution.
    func testSayingNothingWasUsedIsRefused() throws {
        let plan = GasEngine.plan(try doc(fixture), cylinderID: "c1", leftInCylinder: 280)
        XCTAssertFalse(plan.ok)
        XCTAssertFalse(plan.error.isEmpty)
    }

    /// A closed cylinder takes nothing more.
    func testAClosedCylinderTakesNothing() throws {
        let closed = try doc("""
        {"per":3,"gasCylinders":[{"id":"c1","closed":true,"remainingCents":0}],
         "meals":[{"id":"m1","date":"2026-12-02","name":"فطار","total":100,"eaters":["o1"],"gasCylinder":"c1"}]}
        """)
        XCTAssertFalse(GasEngine.plan(closed, cylinderID: "c1", leftInCylinder: 0).ok)
    }

    /// With no meal marked as using the cylinder there is nothing to carry the cost.
    func testNoWaitingMealsIsRefused() throws {
        let none = try doc("""
        {"per":3,"gasCylinders":[{"id":"c1","closed":false,"remainingCents":28000}],
         "meals":[{"id":"m1","date":"2026-12-02","name":"فطار","total":100,"eaters":["o1"]}]}
        """)
        let plan = GasEngine.plan(none, cylinderID: "c1", leftInCylinder: 200)
        XCTAssertFalse(plan.ok)
        XCTAssertTrue(plan.error.contains("وجبات"), plan.error)
    }

    /// A meal with no one at it cannot be charged, so the whole distribution waits.
    func testAMealWithNoEatersStopsTheDistribution() throws {
        let empty = try doc("""
        {"per":3,"gasCylinders":[{"id":"c1","closed":false,"remainingCents":28000}],
         "meals":[{"id":"m1","date":"2026-12-02","name":"فطار","total":100,"eaters":["o1"],"gasCylinder":"c1"},
                  {"id":"m2","date":"2026-12-03","name":"غدا","total":100,"eaters":[],"gasCylinder":"c1"}]}
        """)
        XCTAssertFalse(GasEngine.plan(empty, cylinderID: "c1", leftInCylinder: 200).ok)
    }

    /// A share landing on a man who is no longer on the roll would leave the cylinder short by
    /// money nobody carries, so the distribution waits instead.
    func testAMealWithAnOfficerOffTheRollStopsTheDistribution() throws {
        let gone = try doc("""
        {"per":3,"officers":[{"id":"o1","name":"محمود"}],
         "gasCylinders":[{"id":"c1","closed":false,"remainingCents":28000}],
         "meals":[{"id":"m1","date":"2026-12-02","name":"فطار","total":100,
                   "eaters":["o1","o9"],"gasCylinder":"c1"}]}
        """)
        XCTAssertFalse(GasEngine.plan(gone, cylinderID: "c1", leftInCylinder: 200).ok)
    }

    // MARK: a meal's gas over the men who ate it

    /// 10.00 over three men is 3.33 each and the odd piastre on the last of them, and the shares
    /// add up to the meal's gas exactly.
    func testAMealsGasGoesToTheMenWhoAteItWithTheOddPiastreLast() {
        let shares = GasEngine.shares(cents: 1000, eaters: ["o2", "o1", "o3"])
        XCTAssertEqual(shares.map { $0.id }, ["o1", "o2", "o3"])
        XCTAssertEqual(shares.map { $0.cents }, [333, 333, 334])
        XCTAssertEqual(shares.reduce(0) { $0 + $1.cents }, 1000)
    }

    /// Whatever the remainder is, it lands on the last man and the total is exact.
    func testTheSharesAlwaysAddUpToTheMealsGas() {
        for cents in [1001, 5000, 2667, 1, 999] {
            let shares = GasEngine.shares(cents: cents, eaters: ["o1", "o2", "o3", "o4"])
            XCTAssertEqual(shares.reduce(0) { $0 + $1.cents }, cents, "\(cents) did not add up")
        }
    }

    // MARK: which cylinder is in use

    /// The cylinder the mess draws from is the open one that is not waiting its turn.
    func testTheActiveCylinderIsTheOpenOneNotTheWaitingOne() throws {
        let both = try doc("""
        {"per":3,"gasCylinders":[{"id":"c1","closed":true,"remainingCents":0},
                                 {"id":"c2","closed":false,"waiting":true,"remainingCents":35000},
                                 {"id":"c3","closed":false,"remainingCents":35000}]}
        """)
        XCTAssertEqual(GasSource.active(both)?.id, "c3")

        let waitingOnly = try doc("""
        {"per":3,"gasCylinders":[{"id":"c2","closed":false,"waiting":true,"remainingCents":35000}]}
        """)
        XCTAssertNil(GasSource.active(waitingOnly), "a cylinder waiting its turn is not drawn from")
    }
}
