import XCTest
@testable import Sufra

/// One reader for the numbers the manager types (item 115).
///
/// The app used to read figures two ways: some screens stripped only the ASCII comma, others also
/// handled the Arabic decimal separator, and none of them folded Arabic-Indic digits. So the same
/// amount typed in Arabic landed as zero on the screens that stripped one way and as a number on the
/// others. This pins every shape of a typed figure to one number.
final class NumberReaderTests: XCTestCase {

    func testEveryWayHeWritesANumberReadsTheSame() {
        // ASCII
        XCTAssertEqual(parseNumber("1234"), 1234, accuracy: 0.001)
        XCTAssertEqual(parseNumber("1,234"), 1234, accuracy: 0.001)
        XCTAssertEqual(parseNumber("1234.5"), 1234.5, accuracy: 0.001)
        XCTAssertEqual(parseNumber("12,500.75"), 12500.75, accuracy: 0.001)

        // Arabic-Indic digits, with the Arabic decimal separator and the Arabic thousands mark
        XCTAssertEqual(parseNumber("١٢٣٤"), 1234, accuracy: 0.001)
        XCTAssertEqual(parseNumber("١٢٣٤٫٥"), 1234.5, accuracy: 0.001)
        XCTAssertEqual(parseNumber("١٢٬٥٠٠٫٧٥"), 12500.75, accuracy: 0.001)
        XCTAssertEqual(parseNumber("١٢٬٣٤٥٫٦٧"), 12345.67, accuracy: 0.001)

        // spaces around it, and a figure with nothing in it
        XCTAssertEqual(parseNumber(" ٣٠٠ "), 300, accuracy: 0.001)
        XCTAssertEqual(parseNumber(""), 0)
        XCTAssertEqual(parseNumber("مفيش"), 0)
    }

    /// The figure the daily close reads off its count field is the drawer's money: an Arabic figure
    /// there must be the same number the manager meant, not zero.
    func testAnArabicCountIsMoneyNotZero() {
        let counted = parseNumber("١٢٬٣٤٥٫٦٧")
        XCTAssertEqual(counted, 12345.67, accuracy: 0.001)
        XCTAssertGreaterThan(counted, 0, "an Arabic figure read as zero is the defect this pins")
    }

    /// And a figure stored in the document as text — which some rows are — reads the same way.
    func testAStoredArabicFigureReadsAsMoney() {
        XCTAssertEqual(parseNumber("٥٠٠"), 500, accuracy: 0.001)
        XCTAssertEqual(parseNumber("٥٠٠٫٢٥"), 500.25, accuracy: 0.001)
    }
}
