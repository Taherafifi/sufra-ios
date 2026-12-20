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
        XCTAssertEqual(NumberField.number("1234") ?? -1, 1234, accuracy: 0.001)
        XCTAssertEqual(NumberField.number("1,234") ?? -1, 1234, accuracy: 0.001)
        XCTAssertEqual(NumberField.number("1234.5") ?? -1, 1234.5, accuracy: 0.001)
        XCTAssertEqual(NumberField.number("12,500.75") ?? -1, 12500.75, accuracy: 0.001)

        // Arabic-Indic digits, with the Arabic decimal separator and the Arabic thousands mark
        XCTAssertEqual(NumberField.number("١٢٣٤") ?? -1, 1234, accuracy: 0.001)
        XCTAssertEqual(NumberField.number("١٢٣٤٫٥") ?? -1, 1234.5, accuracy: 0.001)
        XCTAssertEqual(NumberField.number("١٢٬٥٠٠٫٧٥") ?? -1, 12500.75, accuracy: 0.001)
        XCTAssertEqual(NumberField.number("١٢٬٣٤٥٫٦٧") ?? -1, 12345.67, accuracy: 0.001)

        // spaces around it, and a figure with nothing in it
        XCTAssertEqual(NumberField.number(" ٣٠٠ ") ?? -1, 300, accuracy: 0.001)
        XCTAssertNil(NumberField.number(""), "الخانة الفاضية مش رقم")
        XCTAssertNil(NumberField.number("مفيش"), "«مفيش» مش رقم ومش صفر")
    }

    /// The figure the daily close reads off its count field is the drawer's money: an Arabic figure
    /// there must be the same number the manager meant, not zero.
    func testAnArabicCountIsMoneyNotZero() {
        let counted = NumberField.number("١٢٬٣٤٥٫٦٧") ?? 0
        XCTAssertEqual(counted, 12345.67, accuracy: 0.001)
        XCTAssertGreaterThan(counted, 0, "an Arabic figure read as zero is the defect this pins")
    }

    /// And a figure stored in the document as text — which some rows are — reads the same way.
    func testAStoredArabicFigureReadsAsMoney() {
        XCTAssertEqual(NumberField.number("٥٠٠") ?? -1, 500, accuracy: 0.001)
        XCTAssertEqual(NumberField.number("٥٠٠٫٢٥") ?? -1, 500.25, accuracy: 0.001)
    }
}
