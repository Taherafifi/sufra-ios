import XCTest
@testable import Sufra

/// One list of units, read by every screen that offers one: a unit added here is offered by the
/// purchase line, the issue line and the spoken sentence without a second edit anywhere.
final class UnitsListTests: XCTestCase {

    /// The nine he named, شيكارة among them.
    func testTheOneListHoldsTheNineUnits() {
        XCTAssertEqual(Units.all.count, 9)
        XCTAssertTrue(Units.all.contains("شيكارة"))
        XCTAssertTrue(Units.all.contains("كيلو"))
        XCTAssertTrue(Units.all.contains("دستة"))
    }

    /// A spoken sentence finds its unit from the same list, and a word Units already knows —
    /// «كيلوجرام» — still reads as one without a second list to keep in step.
    func testTheParserReadsItsUnitsFromTheSameList() throws {
        let sack = try XCTUnwrap(SentenceParser.parse("اشتريت خمسة شيكارة اسمنت بمية جنيه"))
        XCTAssertEqual(sack.unit, "شيكارة")
        let kilo = try XCTUnwrap(SentenceParser.parse("اشتريت خمسة كيلوجرام طماطم بخمسين جنيه"))
        XCTAssertEqual(kilo.unit, "كيلوجرام")
    }
}
