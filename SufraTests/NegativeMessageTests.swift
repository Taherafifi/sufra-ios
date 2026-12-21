import XCTest
@testable import Sufra

/// F-01: رقم بالسالب كان بيتقال عليه «مش رقم مفهوم» — وهو رقم مفهوم، بس مش مقبول في الخانة دي.
/// الرفض نفسه ما اتغيّرش، النص بس.
final class NegativeMessageTests: XCTestCase {

    func testANegativeFigureIsRefusedWithItsOwnSentence() {
        let out = NumberField.read("-50").refusal("المبلغ", need: .figure)
        XCTAssertEqual(out, "المبلغ: «-50» بالسالب. اكتبه بالموجب.")
    }

    func testANonNumberStillSaysItIsNotANumber() {
        let out = NumberField.read("خمسين").refusal("المبلغ", need: .figure)
        XCTAssertEqual(out, "المبلغ: «خمسين» مش رقم مفهوم. اكتبه زي 1234.5")
    }

    /// نفس الجملة وهي بيكتب، مش بس عند الدوس.
    func testTheTypedMessageMatches() {
        XCTAssertEqual(NumberField.read("-5").typedRefusal("المبلغ"),
                       NumberField.read("-5").refusal("المبلغ", need: .figure))
    }
}
