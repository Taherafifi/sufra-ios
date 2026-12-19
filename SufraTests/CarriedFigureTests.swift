import XCTest
@testable import Sufra

/// الأرقام المرحّلة: a figure is read as a number whichever way the document wrote it.
///
/// The close read the carried consumption with `as? Double`, so a whole number was not a Double and
/// the carry was dropped in silence: the kitchen's balance came back as if nothing had been eaten.
final class CarriedFigureTests: XCTestCase {

    func testAWholeNumberIsANumber() {
        XCTAssertEqual(CarriedFigure.map(["أرز": 3])["أرز"] ?? -1, 3, accuracy: 0.001)
    }

    func testADecimalIsANumber() {
        XCTAssertEqual(CarriedFigure.map(["أرز": 3.5])["أرز"] ?? -1, 3.5, accuracy: 0.001)
    }

    func testNSNumberIsANumber() {
        XCTAssertEqual(CarriedFigure.map(["أرز": NSNumber(value: 3)])["أرز"] ?? -1, 3, accuracy: 0.001)
    }

    func testTextIsReadToo() {
        XCTAssertEqual(CarriedFigure.map(["أرز": "3"])["أرز"] ?? -1, 3, accuracy: 0.001)
        XCTAssertEqual(CarriedFigure.map(["أرز": "1,500"])["أرز"] ?? -1, 1500, accuracy: 0.001)
    }

    /// Something that is not a number is left out rather than read as zero: a zero would say the
    /// month carried nothing, which is a different claim.
    func testWhatIsNotANumberIsLeftOut() {
        XCTAssertNil(CarriedFigure.map(["أرز": "كلام"])["أرز"])
        XCTAssertNil(CarriedFigure.map(["أرز": NSNull()])["أرز"])
        XCTAssertTrue(CarriedFigure.map(nil).isEmpty)
        XCTAssertTrue(CarriedFigure.map("مش قاموس").isEmpty)
    }

    func testATypedMapIsKept() {
        let map = CarriedFigure.map(["أرز": 3.0, "سكر": 1.5])
        XCTAssertEqual(map["أرز"] ?? -1, 3, accuracy: 0.001)
        XCTAssertEqual(map["سكر"] ?? -1, 1.5, accuracy: 0.001)
    }
}
