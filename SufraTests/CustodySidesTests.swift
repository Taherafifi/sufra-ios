import XCTest
@testable import Sufra

/// بند ١٠٥: رقم العهد في هيدر الموردين كان بيجمع السالب والموجب في رقم واحد.
///
/// واحد معاه ٢٠٠ وواحد عليه ٥٠ كانوا بيطلعوا «١٥٠» — رقم مالوش معنى، وبيخبّي اللي عليه ورا اللي
/// معاه. الكارت بقى بيقرا الطرفين منفصلين، زي ما كارت الموردين بيعمل مع المستحق والمدفوع زيادة.
final class CustodySidesTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// محمود مستلم عهدة ٢٠٠، وسيد مستلم ٥٠ ورجّع ١٠٠ ← سيد عليه ٥٠.
    private let mixed = """
    {"per":3,"cash0":0,
     "cl":[{"id":"c1","k":"adv","who":"محمود","a":200,"d":"2026-12-01","p":3},
           {"id":"c2","k":"adv","who":"سيد","a":50,"d":"2026-12-01","p":3},
           {"id":"c3","k":"ret","who":"سيد","a":100,"d":"2026-12-02","p":3}]}
    """

    func testTheTwoSidesAreReadApartNotNetted() throws {
        let d = try doc(mixed)
        let sides = BalanceEngine.custodySides(d)
        XCTAssertEqual(sides.held, 200, accuracy: 0.001, "what is in their hands")
        XCTAssertEqual(sides.owed, 50, accuracy: 0.001, "what they owe")
        XCTAssertEqual(BalanceEngine.custodyHeld(d), 150, accuracy: 0.001,
                       "the net stays the net — the card is what reads the two apart")
    }

    /// لما كلهم معاهم فلوس، مفيش سطر «عليهم» أصلاً.
    func testWithNobodyOwingTheOwedSideIsZero() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "cl":[{"id":"c1","k":"adv","who":"محمود","a":200,"d":"2026-12-01","p":3}]}
        """)
        let sides = BalanceEngine.custodySides(d)
        XCTAssertEqual(sides.held, 200, accuracy: 0.001)
        XCTAssertEqual(sides.owed, 0, accuracy: 0.001)
    }

    /// واللي عليه بس: الطرف التاني صفر، ورقمه مايتلخبطش.
    func testWithNobodyHoldingTheHeldSideIsZero() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "cl":[{"id":"c1","k":"adv","who":"سيد","a":50,"d":"2026-12-01","p":3},
               {"id":"c2","k":"ret","who":"سيد","a":120,"d":"2026-12-02","p":3}]}
        """)
        let sides = BalanceEngine.custodySides(d)
        XCTAssertEqual(sides.held, 0, accuracy: 0.001)
        XCTAssertEqual(sides.owed, 70, accuracy: 0.001)
    }
}
