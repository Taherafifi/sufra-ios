import XCTest
@testable import Sufra

/// D4: تصحيح رصيد افتتاحي. الرقم الغلط ليه طريق تصحيح بعد الفتح، والطريق ده بيسيب القديم في السجل
/// ومابيلمسش أي رقم تاني.
final class OpeningCorrectionTests: XCTestCase {

    private func doc(cash: Double = 6900, stock: Double = 1200, gas: Double = 300,
                     cash0: Double = 6900) -> [String: Any] {
        let books: [String: Any] = ["open": true, "cash": cash, "stock": stock,
                                    "gas": gas, "equity": 8400]
        return ["cash0": cash0, "books": books]
    }

    func testTheFieldIsNamedTheWayTheBoxIsNamed() {
        XCTAssertEqual(OpeningCorrection.Field.cash.label, "كاش في الخزنة دلوقتي")
        XCTAssertEqual(OpeningCorrection.Field.stock.label, "بضاعة في المخزن")
        XCTAssertEqual(OpeningCorrection.Field.gas.label, "غاز في الأنبوبة")
        for field in OpeningCorrection.Field.allCases {
            XCTAssertFalse(field.label.contains("books."), "المفتاح مابيوصلش للشاشة: \(field.label)")
        }
    }

    func testTheLineCarriesTheOldFigureTheNewOneAndTheSignedDifference() {
        let line = OpeningCorrection.line(.cash, from: 6900, to: 7500)
        XCTAssertTrue(line.contains("كاش في الخزنة دلوقتي"), line)
        XCTAssertTrue(line.contains("6,900"), line)
        XCTAssertTrue(line.contains("7,500"), line)
        XCTAssertTrue(line.contains("+600"), line)
        XCTAssertFalse(line.contains("{"), "الفراغات فضلت في النص: \(line)")
    }

    func testADifferenceDownIsWrittenWithItsSign() {
        let line = OpeningCorrection.line(.gas, from: 300, to: 250)
        XCTAssertTrue(line.contains("−50"), line)
    }

    func testTheLogLineSaysItIsAnOpeningCorrectionAndNamesTheField() {
        let log = OpeningCorrection.logLine(.stock, from: 1200, to: 1500)
        XCTAssertTrue(log.hasPrefix("تصحيح افتتاحي"), log)
        XCTAssertTrue(log.contains("بضاعة في المخزن"), log)
        XCTAssertTrue(log.contains("+300"), log)
        XCTAssertFalse(log.contains("books."), log)
    }

    func testCorrectingCashMovesTheDrawerItStartsFrom() throws {
        let next = try XCTUnwrap(OpeningCorrection.corrected(doc(), field: .cash, to: 7500, at: 1))
        XCTAssertEqual(OpeningCorrection.current(next, .cash), 7500, accuracy: 0.005)
        XCTAssertEqual((next["cash0"] as? Double) ?? 0, 7500, accuracy: 0.005)
    }

    func testCorrectingStockLeavesEveryOtherFigureAlone() throws {
        let next = try XCTUnwrap(OpeningCorrection.corrected(doc(), field: .stock, to: 1500, at: 1))
        XCTAssertEqual(OpeningCorrection.current(next, .stock), 1500, accuracy: 0.005)
        XCTAssertEqual(OpeningCorrection.current(next, .cash), 6900, accuracy: 0.005)
        XCTAssertEqual(OpeningCorrection.current(next, .gas), 300, accuracy: 0.005)
        XCTAssertEqual((next["cash0"] as? Double) ?? 0, 6900, accuracy: 0.005)
    }

    func testTheSameFigureIsNotASettlement() {
        XCTAssertNil(OpeningCorrection.corrected(doc(), field: .cash, to: 6900, at: 1),
                     "رقم زي ما هو مش تصحيح، والزرار مايفتحش")
    }

    func testTheOldFigureIsStillWhereItWasReadFrom() throws {
        let before = doc()
        _ = try XCTUnwrap(OpeningCorrection.corrected(before, field: .cash, to: 7500, at: 1))
        XCTAssertEqual(OpeningCorrection.current(before, .cash), 6900, accuracy: 0.005,
                       "التصحيح مابيمسحش الرصيد اللي كان")
    }

    func testTheWordsAreTheOnesTheScreenAsksFor() {
        XCTAssertEqual(OpeningCorrection.text("books.correctButton"), "صحّح الأرصدة الافتتاحية")
        XCTAssertEqual(OpeningCorrection.text("books.correctTitle"), "تصحيح رصيد افتتاحي")
        XCTAssertEqual(OpeningCorrection.text("books.correctConfirm"), "صحّح")
        XCTAssertEqual(OpeningCorrection.text("books.correctCancel"), "إلغاء")
        XCTAssertTrue(OpeningCorrection.text("books.correctBody").contains("السجل"))
        XCTAssertEqual(OpeningCorrection.text("مفتاح مش موجود"), "")
    }
}
