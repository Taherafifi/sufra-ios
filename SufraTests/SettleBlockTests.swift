import XCTest
@testable import Sufra

/// تصفية الرجل: مابتقفلش وفيه عهدة في إيده أو عجز ما اتدفعش، وكل حركة بتتقال لوحدها بمبلغها.
final class SettleBlockTests: XCTestCase {

    private func doc(custody: String = "", shortage: String = "") throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,"perStart":"2026-12-10",
         "officers":[{"id":"o1","name":"أحمد"},{"id":"o2","name":"محمود"}],
         "cl":[\(custody)],"short":[\(shortage)]}
        """.utf8))
    }

    private let advance = """
    {"id":"c1","k":"adv","who":"أحمد","oid":"o1","a":500,"d":"2026-12-11","p":3}
    """
    private let paidBack = """
    {"id":"c2","k":"ret","who":"أحمد","oid":"o1","a":500,"d":"2026-12-12","p":3}
    """
    private let owed = """
    {"from":"أحمد","oid":"o1","total":300,"got":[],"pays":[]}
    """
    private let partlyPaid = """
    {"from":"أحمد","oid":"o1","total":300,"got":[{"v":120}],"pays":[]}
    """

    func testACustodyInHisHandBlocksTheSettleAndIsSaidWithItsFigure() throws {
        let items = SettleBlock.items(try doc(custody: advance), officerID: "o1")
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].amount, 500, accuracy: 0.005)
        XCTAssertTrue(items[0].reason.contains("عهدة"), items[0].reason)
        XCTAssertTrue(items[0].reason.contains("500"), items[0].reason)
    }

    func testACustodyThatCameBackDoesNotBlock() throws {
        XCTAssertTrue(SettleBlock.items(try doc(custody: "\(advance),\(paidBack)"),
                                        officerID: "o1").isEmpty)
    }

    func testAShortageHeStillOwesBlocksAndOnlyWhatIsLeftIsCounted() throws {
        let full = SettleBlock.items(try doc(shortage: owed), officerID: "o1")
        XCTAssertEqual(full.count, 1)
        XCTAssertEqual(full[0].amount, 300, accuracy: 0.005)
        XCTAssertTrue(full[0].reason.contains("عجز"), full[0].reason)

        let rest = SettleBlock.items(try doc(shortage: partlyPaid), officerID: "o1")
        XCTAssertEqual(rest.count, 1)
        XCTAssertEqual(rest[0].amount, 180, accuracy: 0.005, "اتدفع ١٢٠ من ٣٠٠، فالباقي ١٨٠")
    }

    /// Both at once: two movements, two figures, and the refusal names each one on its own line.
    func testBothAreSaidSeparatelyWithTheirOwnAmounts() throws {
        let d = try doc(custody: advance, shortage: owed)
        let items = SettleBlock.items(d, officerID: "o1")
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items.map { $0.amount }, [500, 300])
        let problem = try XCTUnwrap(SettleBlock.problem(d, officerID: "o1"))
        let bullets = problem.components(separatedBy: "• ").count - 1
        XCTAssertEqual(bullets, 2,
                       "كل حركة على سطرها — مش جملة واحدة عن «حسابه»:\n" + problem)
    }

    func testNothingOpenMeansNoRefusal() throws {
        XCTAssertNil(SettleBlock.problem(try doc(), officerID: "o1"))
    }
}
