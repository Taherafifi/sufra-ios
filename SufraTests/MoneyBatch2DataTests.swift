import XCTest
@testable import Sufra

/// م٢ الران ٢ — الجزء اللي بيتحقق محليًا على محركات Foundation.
/// بنود: ١٤، ١٧، ٩٥، ٩٦.
final class MoneyBatch2DataTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    // MARK: - ١٤ — طلب مؤكد ما اتسجلش بيتسمّى وبيقول ليه

    private func request(_ id: Int, status: String = "confirmed", decidedBy: String = "me",
                         officer: String = "o1", amount: Double = 500,
                         decidedAt: String = "2026-12-18T10:00:00Z") -> PaymentRequest {
        let json = """
        {"id":\(id),"user_id":"u1","officer_ref":"\(officer)","amount":\(amount),
         "accepted":\(amount),"status":"\(status)","decided_by":"\(decidedBy)",
         "decided_at":"\(decidedAt)"}
        """
        // PaymentRequest decodes the server's own row shape
        return try! JSONDecoder().decode(PaymentRequest.self, from: Data(json.utf8))
    }

    private let now = ISO8601DateFormatter().date(from: "2026-12-18T12:00:00Z")!

    func testARequestThisDeviceWillWriteIsNotInTheUnwrittenList() {
        let one = request(1)
        let stuck = PaymentsEngine.unwritten([one], decidedBy: "me", alreadyWritten: [],
                                             officers: ["o1"], now: now)
        XCTAssertTrue(stuck.isEmpty, "it will be written, so there is nothing to report")
        XCTAssertEqual(PaymentsEngine.toReconcile([one], decidedBy: "me", alreadyWritten: [],
                                                  officers: ["o1"], now: now).count, 1,
                       "and the writer does take it")
    }

    func testEachReasonAConfirmedRequestIsLeftBehindIsNamed() {
        let otherManager = request(2, decidedBy: "someone-else")
        let offRoll = request(3, officer: "gone")
        let tooOld = request(4, decidedAt: "2026-10-01T10:00:00Z")
        let list = [otherManager, offRoll, tooOld]
        let stuck = PaymentsEngine.unwritten(list, decidedBy: "me", alreadyWritten: [],
                                             officers: ["o1"], now: now)
        XCTAssertEqual(stuck.count, 3)
        XCTAssertEqual(stuck.first { $0.id == 2 }?.reason, "اتأكد من مسؤول تاني، مش من الجهاز ده")
        XCTAssertEqual(stuck.first { $0.id == 3 }?.reason, "الضابط مش على الكشف")
        XCTAssertEqual(stuck.first { $0.id == 4 }?.reason, "فات عليه ٦٠ يوم")
        // and the writer takes none of them, so the two answers agree
        XCTAssertTrue(PaymentsEngine.toReconcile(list, decidedBy: "me", alreadyWritten: [],
                                                 officers: ["o1"], now: now).isEmpty)
    }

    func testTheLogNamesTheRequestOnceAndNotEveryVisit() throws {
        let one = request(7, decidedBy: "someone-else")
        let stuck = try XCTUnwrap(PaymentsEngine.unwritten([one], decidedBy: "me", alreadyWritten: [],
                                                           officers: ["o1"], now: now).first)
        let line = PaymentsEngine.unwrittenLogLine(stuck, name: "محمد")
        XCTAssertTrue(line.contains("#7"), line)
        XCTAssertTrue(line.contains("محمد"), line)
        XCTAssertTrue(line.contains("اتأكد من مسؤول تاني"), line)

        var book = try raw(#"{"per":3}"#)
        XCTAssertFalse(PaymentsEngine.alreadyLogged(book, id: 7))
        book["log"] = [["t": 1.0, "u": "", "a": line]]
        XCTAssertTrue(PaymentsEngine.alreadyLogged(book, id: 7), "the second visit does not write it again")
        XCTAssertFalse(PaymentsEngine.alreadyLogged(book, id: 8), "another request is still reported")
    }

    // MARK: - ١٧ — كاش رصيد البداية ما بيتكتبش من غير رقم مقروء

    func testAnEmptyOrWordyCashFieldIsRefused() {
        let empty = OpeningEngine.cash(text: "")
        XCTAssertNil(empty.value, "blank is not zero")
        XCTAssertNotNil(empty.problem)
        let words = OpeningEngine.cash(text: "كاش")
        XCTAssertNil(words.value)
        XCTAssertNotNil(words.problem)
    }

    func testTheCashFieldReadsWhatThePhoneWrites() {
        XCTAssertEqual(OpeningEngine.cash(text: "1500").value ?? -1, 1500, accuracy: 1e-9)
        XCTAssertEqual(OpeningEngine.cash(text: " 1500 ").value ?? -1, 1500, accuracy: 1e-9)
        XCTAssertEqual(OpeningEngine.cash(text: "1,500").value ?? -1, 1500, accuracy: 1e-9)
        XCTAssertEqual(OpeningEngine.cash(text: "٠").value ?? -1, 0, accuracy: 1e-9)
        XCTAssertEqual(OpeningEngine.cash(text: "١٢٣٤").value ?? -1, 1234, accuracy: 1e-9)
        XCTAssertNil(OpeningEngine.cash(text: "1500").problem)
    }

    // MARK: - ٩٥ — تاريخ السعر بيقول إنه على جزء من المشتريات

    func testPriceHistoryNamesThePurchasesItCouldNotConvert() throws {
        let d = try doc("""
        {"per":3,"buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"p":3,"d":"2026-12-01"},
                         {"item":"أرز","unit":"شيكارة","qty":1,"total":900,"paid":900,"p":3,"d":"2026-12-05"}]}
        """)
        let row = try XCTUnwrap(PurchasesEngine.priceHistory(d).first { $0.item == "أرز" })
        XCTAssertEqual(row.skipped, 1, "the sack is named, not silently dropped")
        XCTAssertEqual(row.last, 32, accuracy: 1e-9, "and the kilo row still counts")
        XCTAssertEqual(row.min, 32, accuracy: 1e-9)
        XCTAssertEqual(row.max, 32, accuracy: 1e-9)
    }

    // MARK: - ٩٦ — أرخص مورد ما بيتقلبش بين متساويين

    func testTheCheapestSupplierDoesNotFlipBetweenTwoEqualPrices() throws {
        let d = try doc("""
        {"per":3,"buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"p":3,"d":"2026-12-01","who":"بدر"},
                         {"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"p":3,"d":"2026-12-02","who":"أحمد"}]}
        """)
        let row = try XCTUnwrap(PurchasesEngine.priceHistory(d).first { $0.item == "أرز" })
        XCTAssertEqual(row.cheapestPrice, 32, accuracy: 1e-9)
        XCTAssertEqual(row.cheapestWho, "أحمد", "the name breaks the tie, so the answer never moves")
    }
}
