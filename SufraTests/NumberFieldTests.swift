import XCTest
@testable import Sufra

/// A box holds one of three things, and each has its own answer (items 44، 115، 264).
final class NumberFieldTests: XCTestCase {

    /// The one that started this: a figure written with the Arabic keyboard is a figure, not zero.
    func testArabicDigitsAreAFigureAndNotZero() {
        XCTAssertEqual(NumberField.read("١٢٣"), .number(123))
        XCTAssertEqual(NumberField.read("١٢٣٫٤٥"), .number(123.45))
        XCTAssertEqual(NumberField.read(" ١٢٠ ").value, 120)
        XCTAssertEqual(NumberField.read("۱۲۳"), .number(123), "the Persian keyboard writes the same figure")
    }

    func testTheThousandsMarksAndThePointReadTheWayTheyAreWritten() {
        XCTAssertEqual(NumberField.read("1,234.5"), .number(1234.5))
        XCTAssertEqual(NumberField.read("١٬٢٣٤"), .number(1234))
        XCTAssertEqual(NumberField.read("1,200").value, 1200)
    }

    func testAWrittenZeroIsANumberAndNotAMistakeEverywhere() {
        XCTAssertEqual(NumberField.read("0"), .number(0))
        XCTAssertEqual(NumberField.read("٠"), .number(0))
        XCTAssertTrue(NumberField.read("٠").isWrittenZero)
        XCTAssertNil(NumberField.read("0").refusal("الجرد"))
    }

    func testAnEmptyBoxIsBlankAndSaysSo() {
        XCTAssertEqual(NumberField.read(""), .blank)
        XCTAssertEqual(NumberField.read("   "), .blank)
        let nothing: String? = nil
        XCTAssertEqual(NumberField.read(nothing), .blank)
        XCTAssertEqual(NumberField.read("").refusal("الجرد"), "اكتب الجرد الأول.")
    }

    func testTextThatIsNotAFigureIsRefusedAndNeverBecomesZero() {
        let field = NumberField.read("مفيش")
        XCTAssertEqual(field, .unreadable("مفيش"))
        XCTAssertNil(field.value, "text is not a figure, and it is certainly not zero")
        XCTAssertEqual(field.refusal("الجرد"), "«مفيش» مش رقم. اكتب رقم، أو سيب الخانة فاضية.")
        XCTAssertEqual(NumberField.read("12abc"), .unreadable("12abc"))
        XCTAssertEqual(NumberField.read("1.2.3"), .unreadable("1.2.3"))
    }

    func testAZeroWhereZeroIsAMistakeIsRefused() {
        let field = NumberField.read("٠")
        XCTAssertNotNil(field.refusal("جرد الخزنة", zeroIsMistake: true))
        XCTAssertNil(field.refusal("جرد الخزنة"))
    }

    /// The old reader keeps its answer for the display paths that still use it, over the same
    /// folding and not a second rule (item 115).
    func testParseNumberFoldsTheSameWay() {
        XCTAssertEqual(parseNumber("١٢٠"), 120)
        XCTAssertEqual(parseNumber("١٢٣٫٤٥"), 123.45)
        XCTAssertEqual(parseNumber("1,234.5"), 1234.5)
        XCTAssertEqual(parseNumber("مفيش"), 0)
        XCTAssertEqual(parseNumber(""), 0)
    }
}
