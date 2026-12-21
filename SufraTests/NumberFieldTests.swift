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
        XCTAssertEqual(NumberField.read("").refusal("الجرد"), "اكتب الجرد الأول، زي 1234.5")
    }

    func testTextThatIsNotAFigureIsRefusedAndNeverBecomesZero() {
        let field = NumberField.read("مفيش")
        XCTAssertEqual(field, .unreadable("مفيش"))
        XCTAssertNil(field.value, "text is not a figure, and it is certainly not zero")
        XCTAssertEqual(field.refusal("الجرد"),
                       "الجرد: «مفيش» مش رقم مفهوم. اكتبه زي 1234.5")
        XCTAssertEqual(NumberField.read("12abc"), .unreadable("12abc"))
        XCTAssertEqual(NumberField.read("1.2.3"), .unreadable("1.2.3"))
    }

    func testAZeroWhereZeroIsAMistakeIsRefused() {
        let field = NumberField.read("٠")
        XCTAssertNotNil(field.refusal("جرد الخزنة", zeroIsMistake: true))
        XCTAssertNil(field.refusal("جرد الخزنة"))
    }

    /// The same text is a figure in one box and a mistake in another (item 44). An empty row in
    /// the collection means «مقبوضش منه حاجة»; an empty count in the stocktake means the count was
    /// never written, and a written zero there is a mistake, not a count.
    func testWhatAWriteNeedsFromTheBox() {
        XCTAssertEqual(NumberField.read("").take("المبلغ", .figure),
                       .refused("اكتب المبلغ الأول، زي 1234.5"))
        XCTAssertEqual(NumberField.read("  ").take("العدّ", .count),
                       .refused("اكتب العدّ الأول، زي 12"))
        XCTAssertEqual(NumberField.read("").take("الاسم", .optional), .empty)
        XCTAssertEqual(NumberField.read("0").take("المبلغ", .figure), .value(0))
        XCTAssertEqual(NumberField.read("0").take("المتبقي", .optional), .value(0))
        XCTAssertEqual(NumberField.read("١٤").take("جرد الخزنة", .count), .value(14))
        XCTAssertEqual(NumberField.read("٠").take("جرد الخزنة", .count),
                       .refused("جرد الخزنة: الصفر علامة غلط، مش عدّ. اكتب العدّ الحقيقي، زي 12"))
        XCTAssertEqual(NumberField.read("1.234,5").take("المبلغ", .figure),
                       .refused("المبلغ: «1.234,5» مش رقم مفهوم. اكتبه زي 1234.5"))
        XCTAssertEqual(NumberField.read("مفيش").take("العدّ", .count),
                       .refused("العدّ: «مفيش» مش رقم مفهوم. اكتبه زي 12"))
    }

    /// A comma is a thousands mark only when exactly three digits follow it and then a separator or
    /// the end. Anything else is refused, never guessed (item 44).
    func testACommaIsOnlyAThousandsMarkWhereItBelongs() {
        XCTAssertEqual(NumberField.read("12,345"), .number(12345))
        XCTAssertEqual(NumberField.read("1,234,567.8"), .number(1234567.8))
        XCTAssertEqual(NumberField.read("1.234,5"), .unreadable("1.234,5"),
                       "the European order is a different figure: refused, not guessed")
        XCTAssertEqual(NumberField.read("1,23.5"), .unreadable("1,23.5"))
        XCTAssertEqual(NumberField.read("123,4567"), .unreadable("123,4567"))
    }

    /// What the app prints is what it reads. `NumberText.plain` groups with commas and points the
    /// decimal, and every figure it prints has to come back as the same figure — otherwise the
    /// display-then-read loop is open again (item 44).
    func testWhatPlainPrintsReadsBackAsTheSameFigure() {
        for value in [1234.5, 0.75, 1234.56, 1_234_567.89, 0.0] {
            let printed = NumberText.plain(value)
            XCTAssertEqual(NumberField.read(printed).value, value,
                           "plain(\(value)) printed \(printed)")
        }
    }

    /// `parseNumber` اتشال: اللي مش رقم بقى nil مش صفر، والقارئ الواحد هو اللي بيقرا (قرار 5).
    func testTheOneReaderFoldsAndRefusesInsteadOfAnsweringZero() {
        XCTAssertEqual(NumberField.number("١٢٠"), 120)
        XCTAssertEqual(NumberField.number("١٢٣٫٤٥"), 123.45)
        XCTAssertEqual(NumberField.number("1,234.5"), 1234.5)
        XCTAssertNil(NumberField.number("مفيش"), "«مفيش» مش رقم، ومش صفر")
        XCTAssertNil(NumberField.number(""), "الخانة الفاضية مش رقم")
    }
}
