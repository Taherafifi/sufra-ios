import XCTest
@testable import Sufra

/// المراقبة fixes and the undo behind them. These tests work on the raw document
/// dictionary the app writes back, so they cover the whole path: the plan
/// mutates the document, the snapshot puts it back.
final class MonitorPlanTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        let obj = try JSONSerialization.jsonObject(with: Data(json.utf8))
        return try XCTUnwrap(obj as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        let data = try JSONSerialization.data(withJSONObject: raw)
        return try JSONDecoder().decode(BattalionData.self, from: data)
    }

    private func meals(_ raw: [String: Any]) -> [[String: Any]] {
        raw["meals"] as? [[String: Any]] ?? []
    }

    private let fixture = """
    {"per":3,"perStart":"2026-12-15",
     "officers":[{"id":"o1","name":"محمود","ph":"0100","req":100,"dep":100}],
         "deps":[{"o":"o1","a":100,"cash":true,"folded":false,"d":"2026-12-02"}],
     "gasCylinders":[{"id":"c1","closed":true,"remainingCents":0}],
     "meals":[
       {"id":"g1","date":"2026-12-15","t":"l","name":"غدا","total":300,"eaters":["o1"],
        "gasCylinder":"c1","ings":[{"n":"لحمة","s":"b","q":2,"p":150}]},
       {"id":"z1","date":"2026-12-15","t":"l","name":"وجبة","total":0,"eaters":["o1"]},
       {"id":"d1","date":"2026-12-14","t":"l","name":"عشا","total":200,"eaters":["o1"],
        "ings":[{"n":"جبنة","s":"b","q":1,"p":200}]},
       {"id":"d2","date":"2026-12-14","t":"l","name":"عشا","total":200,"eaters":["o1"],
        "ings":[{"n":"جبنة","s":"b","q":1,"p":200}]}
     ]}
    """

    func testThereIsAPlanForEachFixableFinding() throws {
        let d = try doc(try raw(fixture))
        let plans = MonitorEngine.plans(d)
        XCTAssertNotNil(plans["tag:c1"])
        XCTAssertNotNil(plans["noprice0"])
        XCTAssertNotNil(plans["dup"])
        // advice-only findings get no plan
        XCTAssertNil(plans["phone"])
        XCTAssertNil(plans["open"])
    }

    func testClearingTheGasTagLeavesTheMoneyAlone() throws {
        var r = try raw(fixture)
        let plan = try XCTUnwrap(MonitorEngine.plans(try doc(r))["tag:c1"])
        plan.apply(&r)

        let after = meals(r)
        let meal = try XCTUnwrap(after.first { ($0["id"] as? String) == "g1" })
        XCTAssertNil(meal["gasCylinder"])
        XCTAssertNil(meal["gasCents"])
        XCTAssertNil(meal["gasShares"])
        // the meal itself and its money are untouched
        XCTAssertEqual(meal["total"] as? Double ?? -1, 300, accuracy: 0.001)
        XCTAssertEqual(after.count, 4)
    }

    func testDeletingTheZeroMealsOnlyRemovesThose() throws {
        var r = try raw(fixture)
        let plan = try XCTUnwrap(MonitorEngine.plans(try doc(r))["noprice0"])
        plan.apply(&r)
        XCTAssertEqual(meals(r).map { $0["id"] as? String }, ["g1", "d1", "d2"])
    }

    func testDeletingDuplicatesKeepsTheFirstCopy() throws {
        var r = try raw(fixture)
        let plan = try XCTUnwrap(MonitorEngine.plans(try doc(r))["dup"])
        plan.apply(&r)
        let ids = meals(r).map { $0["id"] as? String }
        XCTAssertTrue(ids.contains("d1"))
        XCTAssertFalse(ids.contains("d2"))
    }

    /// The undo path: push a snapshot, change the document, then pop it back and
    /// find the document exactly as it was.
    func testUndoPutsTheDocumentBack() throws {
        let before = try raw(fixture)
        var working = try XCTUnwrap(UndoStack.push(before, label: "حذف وجبة", at: 1_000))

        let plan = try XCTUnwrap(MonitorEngine.plans(try doc(working))["noprice0"])
        plan.apply(&working)
        XCTAssertFalse(meals(working).contains { ($0["id"] as? String) == "z1" })
        XCTAssertEqual(UndoStack.labels(working), ["حذف وجبة"])

        let popped = try XCTUnwrap(UndoStack.pop(working))
        XCTAssertEqual(popped.label, "حذف وجبة")
        let restored = meals(popped.restored).map { $0["id"] as? String }
        XCTAssertEqual(restored, ["g1", "z1", "d1", "d2"])
        XCTAssertTrue(UndoStack.isEmpty(popped.restored))
    }

    func testUndoOnAnEmptyStackDoesNothing() throws {
        let r = try raw(fixture)
        XCTAssertTrue(UndoStack.isEmpty(r))
        XCTAssertNil(UndoStack.pop(r))
    }

    func testTheStackKeepsOnlyFiveSnapshots() throws {
        var doc = try raw(fixture)
        for i in 1...7 {
            doc = try XCTUnwrap(UndoStack.push(doc, label: "عملية \(i)", at: Double(i) * 1000))
        }
        let labels = UndoStack.labels(doc)
        XCTAssertEqual(labels.count, 5)
        XCTAssertEqual(labels.first, "عملية 3")
        XCTAssertEqual(labels.last, "عملية 7")
    }

    /// Two undos in a row walk back two operations, newest first.
    func testTwoUndosWalkBackInOrder() throws {
        var doc = try raw(fixture)
        doc = try XCTUnwrap(UndoStack.push(doc, label: "أول", at: 1_000))
        doc = try XCTUnwrap(UndoStack.push(doc, label: "تاني", at: 2_000))

        let one = try XCTUnwrap(UndoStack.pop(doc))
        XCTAssertEqual(one.label, "تاني")
        let two = try XCTUnwrap(UndoStack.pop(one.restored))
        XCTAssertEqual(two.label, "أول")
        XCTAssertTrue(UndoStack.isEmpty(two.restored))
    }
}
