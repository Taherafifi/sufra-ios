import XCTest
@testable import Sufra

/// طلبات السداد: what may be submitted, what a decision needs, the key that stops a double charge,
/// and the row the document gets once a request is confirmed. No server and no phone involved.
final class PaymentsEngineTests: XCTestCase {

    private func request(_ json: String) throws -> PaymentRequest {
        try JSONDecoder().decode(PaymentRequest.self, from: Data(json.utf8))
    }

    private let pending = """
    {"id":7,"user_id":"u1","officer_ref":"o1","officer_name":"محمود","amount":300,"note":"تحويل",
     "status":"pending","created_at":"2026-12-15T18:00:00Z","decision_note":""}
    """

    private let confirmed = """
    {"id":7,"user_id":"u1","officer_ref":"o1","officer_name":"محمود","amount":300,"note":"",
     "status":"confirmed","created_at":"2026-12-15T18:00:00Z","decided_at":"2026-12-16T09:00:00Z",
     "decided_by":"u9","confirmed_amount":250,"decision_note":""}
    """

    // MARK: submitting

    /// بند ١٢٦: شاشة طلبات السداد ما تعرضش طلبات حد تاني.
    /// السيناريو: ضابط عادي فتح الشاشة، والنداء بيجيب `payment_requests` كله وRLS سايبة القراءة
    /// واسعة، فشاشة «مستني قرارك» عنده كانت بتحط طلبات زمايله. المطلوب: الضابط يشوف طلباته هو،
    /// والمسؤول يشوف الكتيبة.
    func testAnOfficerOnlySeesHisOwnRequests() throws {
        let rows = try JSONDecoder().decode([PaymentRequest].self, from: Data("""
        [{"id":1,"user_id":"me","officer_ref":"o1","officer_name":"أنا","amount":100,"note":"",
          "status":"pending","created_at":"2026-12-10T10:00:00Z","decision_note":""},
         {"id":2,"user_id":"other","officer_ref":"o2","officer_name":"زميلي","amount":200,"note":"",
          "status":"pending","created_at":"2026-12-10T11:00:00Z","decision_note":""}]
        """.utf8))
        let mine = PaymentsEngine.visible(rows, myID: "me", isManager: false)
        XCTAssertEqual(mine.map { $0.id }, [1], "the other officer's request is not his to see")
        let all = PaymentsEngine.visible(rows, myID: "me", isManager: true)
        XCTAssertEqual(all.map { $0.id }, [1, 2], "the manager decides for the battalion")
    }

    /// The refusals the web app gives, in its own words - and the cap: he cannot ask for more than
    /// he owes, because the extra would land as credit, which is an advance.
    func testASubmitNeedsAnAmountAndAProof() {
        XCTAssertEqual(PaymentsEngine.submitProblem(amount: 0, hasProof: true, standing: 300), "اكتب المبلغ")
        XCTAssertEqual(PaymentsEngine.submitProblem(amount: 300, hasProof: false, standing: 300),
                       "ارفع صورة إثبات التحويل")
        XCTAssertNil(PaymentsEngine.submitProblem(amount: 300, hasProof: true, standing: 300))
    }

    /// Exactly what he owes goes through; one piastre more is refused, and the figure is named.
    func testASubmitCannotAskForMoreThanHeOwes() {
        XCTAssertNil(PaymentsEngine.submitProblem(amount: 300, hasProof: true, standing: 300))
        XCTAssertEqual(PaymentsEngine.submitProblem(amount: 300.01, hasProof: true, standing: 300),
                       "المبلغ أكبر من اللي عليه: 300 جنيه بس.")
        XCTAssertEqual(PaymentsEngine.submitProblem(amount: 50, hasProof: true, standing: 0),
                       "مفيش عليه حاجة تتحصّل — اللي بينه وبين الميس 0 جنيه.")
    }

    /// A refused payment is kept as a row that names the man, the amount and what he owed - never
    /// written into `pays`.
    func testARefusedPaymentIsKeptAsItsOwnRow() {
        let row = PaymentsEngine.overRow(requestID: 7, officer: "o1", amount: 300, owed: 250,
                                         why: "المبلغ أكبر من اللي عليه: 250 جنيه بس.", at: 1_000)
        XCTAssertEqual(row["req"] as? Int, 7)
        XCTAssertEqual(row["o"] as? String, "o1")
        XCTAssertEqual((row["a"] as? Double) ?? -1, 300, accuracy: 0.001)
        XCTAssertEqual((row["owed"] as? Double) ?? -1, 250, accuracy: 0.001)
        XCTAssertEqual(row["why"] as? String, "المبلغ أكبر من اللي عليه: 250 جنيه بس.")
        XCTAssertTrue((row["id"] as? String ?? "").hasPrefix("over:"))
    }

    /// And المراقبة names it: a refusal nobody sees is a silent write.
    func testARefusedPaymentShowsUpInTheReview() throws {
        let doc = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود"}],
         "payOver":[{"id":"over:7:1000","req":7,"o":"o1","a":300,"owed":250,
                     "why":"المبلغ أكبر من اللي عليه: 250 جنيه بس.","at":1000}]}
        """.utf8))
        let findings = MonitorEngine.overPaymentFindings(doc)
        XCTAssertEqual(findings.count, 1)
        let finding = try XCTUnwrap(findings.first)
        XCTAssertEqual(finding.severity, "warn")
        XCTAssertTrue(finding.title.contains("محمود"), finding.title)
        XCTAssertTrue(finding.title.contains("300"), finding.title)
        XCTAssertTrue(finding.why.contains("250"), finding.why)
    }

    /// The same submit twice carries the same key, so the server can refuse to take the money
    /// twice; a different amount is a different request.
    func testTheSameSubmitCarriesTheSameKey() {
        let a = PaymentsEngine.key(amount: 300, note: "تحويل", proof: "data:image/jpeg;base64,AAA", nonce: "n1")
        let b = PaymentsEngine.key(amount: 300, note: "تحويل", proof: "data:image/jpeg;base64,AAA", nonce: "n1")
        XCTAssertEqual(a, b)
        let c = PaymentsEngine.key(amount: 301, note: "تحويل", proof: "data:image/jpeg;base64,AAA", nonce: "n1")
        XCTAssertNotEqual(a, c, "a different amount is a different request")
        let d = PaymentsEngine.key(amount: 300, note: "تحويل", proof: "data:image/jpeg;base64,AAA", nonce: "n2")
        XCTAssertNotEqual(a, d, "a new form is a new nonce")
    }

    // MARK: deciding

    /// A decision needs a request that is still pending, the manager, the man still on the roll,
    /// and — when approving — a real amount.
    func testADecisionIsRefusedForTheWrongRequestPersonOrAmount() throws {
        let open = try request(pending)
        XCTAssertNil(PaymentsEngine.decisionProblem(open, officerExists: true, isManager: true,
                                                    approving: true, amount: 300))
        XCTAssertNil(PaymentsEngine.decisionProblem(open, officerExists: true, isManager: true,
                                                    approving: false, amount: 0),
                     "a rejection carries no amount")
        XCTAssertEqual(PaymentsEngine.decisionProblem(open, officerExists: true, isManager: false,
                                                      approving: true, amount: 300),
                       "القرار للمسؤول بس.")
        XCTAssertEqual(PaymentsEngine.decisionProblem(open, officerExists: false, isManager: true,
                                                      approving: true, amount: 300),
                       "الضابط ده مش موجود في الميس حاليا")
        XCTAssertEqual(PaymentsEngine.decisionProblem(open, officerExists: true, isManager: true,
                                                      approving: true, amount: 0),
                       "مبلغ غلط")
    }

    /// A request that has been decided cannot be decided again, and one that does not exist is
    /// not a decision either.
    func testADecidedRequestCannotBeDecidedTwice() throws {
        let done = try request(confirmed)
        XCTAssertEqual(PaymentsEngine.decisionProblem(done, officerExists: true, isManager: true,
                                                      approving: true, amount: 300),
                       "الطلب ده مش منتظر قرار.")
        XCTAssertEqual(PaymentsEngine.decisionProblem(nil, officerExists: true, isManager: true,
                                                      approving: true, amount: 300),
                       PaymentsEngine.notPending, "a request that is not there cannot be decided")
    }

    /// The confirmed amount is what the manager accepted, and it is what the document gets.
    func testTheConfirmedAmountIsWhatWasAccepted() throws {
        let done = try request(confirmed)
        XCTAssertEqual(done.accepted, 250, accuracy: 0.001, "he asked 300, the manager confirmed 250")
        XCTAssertEqual(try request(pending).accepted, 300, accuracy: 0.001)
    }

    // MARK: what the document gets

    /// The pays row carries the request id, which is what stops it being written twice.
    func testThePayRowCarriesTheRequestID() {
        let row = PaymentsEngine.payRow(requestID: 7, officer: "o1", amount: 250.005, day: "2026-12-16",
                                        id: "p1")
        XCTAssertEqual(row["o"] as? String, "o1")
        XCTAssertEqual(row["d"] as? String, "2026-12-16")
        XCTAssertEqual((row["req"] as? NSNumber)?.intValue, 7)
        XCTAssertEqual((row["a"] as? NSNumber)?.doubleValue ?? 0, 250.01, accuracy: 0.0001,
                       "written to the piastre")
    }

    /// And the same shape a settle and a collection write: his name on it, and the instant the
    /// money was taken — a row with neither reads as an anonymous figure in آخر الدفعات.
    func testThePayRowCarriesTheNameAndTheTime() {
        let row = PaymentsEngine.payRow(requestID: 7, officer: "o1", amount: 250, day: "2026-12-16",
                                        id: "p1", name: "محمود", at: 1_800_000_000_000)
        XCTAssertEqual(row["n"] as? String, "محمود")
        XCTAssertEqual((row["at"] as? NSNumber)?.doubleValue ?? 0, 1_800_000_000_000,
                       accuracy: 0.5)
        XCTAssertEqual(row["r"] as? String, "الخزنة")
    }

    /// The ids already in the document are read from its own rows, whether the id was written as a
    /// number or a string.
    func testWrittenRequestIDsAreReadFromTheDocument() {
        let raw: [String: Any] = ["pays": [["o": "o1", "a": 100.0, "req": 7],
                                           ["o": "o2", "a": 50.0, "req": "9"],
                                           ["o": "o3", "a": 20.0]]]
        XCTAssertEqual(PaymentsEngine.writtenRequestIDs(raw), [7, 9])
    }

    /// Only a confirmed request this manager decided, not yet written, whose officer is still on
    /// the roll and within sixty days, is written by the reconciliation.
    func testOnlyWhatIsStillOwedToTheDocumentIsWritten() throws {
        let fresh = try request(confirmed)
        let now = try XCTUnwrap(PaymentsEngine.millis("2026-12-16T12:00:00Z")).dateFromMillis
        let roll: Set<String> = ["o1"]

        XCTAssertEqual(PaymentsEngine.toReconcile([fresh], decidedBy: "u9", alreadyWritten: [],
                                                  officers: roll, now: now).map { $0.id }, [7])
        XCTAssertTrue(PaymentsEngine.toReconcile([fresh], decidedBy: "u9", alreadyWritten: [7],
                                                 officers: roll, now: now).isEmpty,
                      "already written once")
        XCTAssertTrue(PaymentsEngine.toReconcile([fresh], decidedBy: "other", alreadyWritten: [],
                                                 officers: roll, now: now).isEmpty,
                      "decided by somebody else")
        XCTAssertTrue(PaymentsEngine.toReconcile([fresh], decidedBy: "u9", alreadyWritten: [],
                                                 officers: [], now: now).isEmpty,
                      "the officer is gone")
        XCTAssertTrue(PaymentsEngine.toReconcile([try request(pending)], decidedBy: "u9",
                                                 alreadyWritten: [], officers: roll,
                                                 now: now).isEmpty,
                      "still pending")
        let later = now.addingTimeInterval(61 * 24 * 60 * 60)
        XCTAssertTrue(PaymentsEngine.toReconcile([fresh], decidedBy: "u9", alreadyWritten: [],
                                                 officers: roll, now: later).isEmpty,
                      "older than sixty days")
    }

    /// The statuses are the web app's own words.
    func testTheStatusLabelsAreTheWebApps() {
        XCTAssertEqual(PaymentsEngine.label("pending"), "منتظر التأكيد")
        XCTAssertEqual(PaymentsEngine.label("confirmed"), "✓ اتأكد")
        XCTAssertEqual(PaymentsEngine.label("rejected"), "✕ مرفوض")
        XCTAssertEqual(PaymentsEngine.label("cancelled"), "ملغي")
    }
}

private extension Double {
    var dateFromMillis: Date { Date(timeIntervalSince1970: self / 1000) }
}
