import Foundation

/// سداد الضباط: the server keeps the requests, the manager's decision is what moves money, and the
/// document only learns it once it is decided. Nothing here writes a payment into the document on
/// the strength of a submit — that is what stops a double charge.
extension AppModel {

    /// كم طلب سداد بيجيب الكشف في المرة: الحد اللي بيعمل نافذة، واللي بيتسمّى في السجل لما يتملي.
    static let paymentPageSize = 40

    private func sendPayments(path: String, method: String, body: [String: Any]?,
                              token: String) async throws -> Data {
        if !WriteGate.allows(path: path, method: method,
                             mayWrite: Config.mayWrite(battalionID: battalionID)) {
            throw ApiError(message: Config.readOnlyNote)
        }
        guard let url = URL(string: SupabaseTarget.current.url.absoluteString + path) else {
            throw ApiError(message: "عنوان السيرفر غلط.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(SupabaseTarget.current.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        req.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw ApiError(message: Self.paymentMessage(text))
        }
        return data
    }

    /// ١٦٤ — الرسالة اللي بتوصل للضابط لما الطلب يفشل. القاعدة نفسها في `PaymentsEngine` عشان
    /// تتثبت بتست من غير ما تحتاج الـAppModel (اللي هو main-actor).
    static func paymentMessage(_ text: String) -> String { PaymentsEngine.serverMessage(text) }

    /// The requests this person may see: an officer sees his own, the manager sees the battalion's.
    func paymentRequests() async -> [PaymentRequest] {
        guard let s = session else { return [] }
        if s.access == "demo" {
            return DemoData.paymentRequests.map { request in
                switch demoDecided[request.id] {
                case "confirmed"?: return request.decided("confirmed", amount: request.amount)
                case "rejected"?: return request.decided("rejected")
                default: return request
                }
            }
        }
        let path = "/rest/v1/payment_requests?select=id,user_id,officer_ref,officer_name,amount,note,"
            + "status,created_at,decided_at,decided_by,confirmed_amount,decision_note&order=id.desc&limit=\(Self.paymentPageSize)"
        guard let data = try? await sendPayments(path: path, method: "GET", body: nil, token: s.access)
        else { return [] }
        let rows = (try? JSONDecoder().decode([PaymentRequest].self, from: data)) ?? []
        // الضابط بيشوف طلباته، والمسؤول بيشوف الكتيبة
        return PaymentsEngine.visible(rows, myID: s.uid,
                                      isManager: Authority.isManager(member?.role))
    }

    /// Sends a payment with its proof. The key is the same for a retried send, so the server can
    /// recognise it and refuse to take the same money twice.
    func submitPayment(amount: Double, note: String, proof: String, nonce: String) async -> Bool {
        guard let s = session else { return false }
        error = nil
        // a request for more than he owes is refused here, where the number is still his to change
        let me = member?.officerRef ?? ""
        let myStanding = BalanceEngine.accounts(doc).rows.first { $0.officerID == me }?.standing ?? 0
        if let problem = PaymentsEngine.submitProblem(amount: amount, hasProof: !proof.isEmpty,
                                                      standing: myStanding) {
            error = problem
            return false
        }
        if s.access == "demo" { return true }
        do {
            _ = try await sendPayments(
                path: "/rest/v1/rpc/submit_payment", method: "POST",
                body: ["p_amount": amount, "p_note": note, "p_proof": proof,
                       "p_key": PaymentsEngine.key(amount: amount, note: note, proof: proof, nonce: nonce)],
                token: s.access)
            return true
        } catch {
            self.error = (error as? ApiError)?.message ?? "الطلب ما اتبعتش. جرّب تاني."
            return false
        }
    }

    /// An officer takes back a request that is still waiting. A decided one cannot be cancelled.
    func cancelPayment(_ id: Int) async -> Bool {
        guard let s = session else { return false }
        error = nil
        if s.access == "demo" { return true }
        do {
            _ = try await sendPayments(path: "/rest/v1/rpc/cancel_payment", method: "POST",
                                       body: ["p_id": id], token: s.access)
            return true
        } catch {
            self.error = (error as? ApiError)?.message ?? "الطلب ما اتلغاش. جرّب تاني."
            return false
        }
    }

    /// The manager's decision. The server refuses a second decision on the same request, so a
    /// double tap cannot decide it twice; the document's own row is written after the server says
    /// yes, keyed by the request id, so it cannot be written twice either.
    func decidePayment(_ request: PaymentRequest, approving: Bool, amount: Double,
                       note: String) async -> PaymentsEngine.DecisionOutcome {
        guard let s = session else { return .refused }
        error = nil
        let officerExists = doc.officers.contains { $0.id == request.officerRef }
        // a member whose role did not load is treated as an officer: the decision is the
        // manager's, and guessing the other way would let the wrong person move money
        let isManager = Authority.isManager(member?.role)
        // a settled account is closed: the settle zeroed it and moved the money, so an approval now
        // would take cash out of the drawer and land on a row that reads zero forever
        let closed = SettleEngine.closedByPaidSettle(doc, officerID: request.officerRef)
        if let problem = PaymentsEngine.decisionProblem(request, officerExists: officerExists,
                                                        isManager: isManager,
                                                        approving: approving, amount: amount,
                                                        closed: closed) {
            error = problem
            return .refused
        }
        // the cap comes before the server is asked: a decision the server takes and the document
        // then refuses would leave the two saying different things
        if approving {
            let owed = BalanceEngine.accounts(doc).rows
                .first { $0.officerID == request.officerRef }?.standing ?? 0
            if let why = PaymentsEngine.collectProblem(standing: owed, amount: amount) {
                error = why
                return .refused
            }
        }
        if s.access == "demo" {
            // the decision has to show on the screen: the demo's list is the only record there is
            // (٢٦١)
            demoDecided[request.id] = approving ? "confirmed" : "rejected"
            return .recorded
        }
        var payload: [String: Any] = ["p_id": request.id, "p_confirm": approving]
        if approving { payload["p_amount"] = amount } else { payload["p_amount"] = NSNull() }
        payload["p_note"] = approving ? "" : note
        do {
            _ = try await sendPayments(path: "/rest/v1/rpc/decide_payment", method: "POST",
                                       body: payload, token: s.access)
        } catch {
            self.error = (error as? ApiError)?.message ?? "القرار ما اتسجلش. جرّب تاني."
            return .refused
        }
        guard approving else {
            await logRejection(request, note: note)
            return .recorded
        }
        // **السيرفر قال آه، والمستند له رأي تاني**: قبل كده النتيجة كانت `true` مهما حصل
        // للكتابة، والشاشة كانت تقول «اتسجّل سداد …» والدفتر مالوش فيه سطر (F-PAY-01).
        let written = await writeConfirmedPayment(request, amount: amount)
        guard written else {
            let name = request.officerName.isEmpty
                ? (doc.officers.first { $0.id == request.officerRef }?.name ?? "")
                : request.officerName
            let why = error ?? ""
            return .confirmedOnly(PaymentsEngine.confirmedOnlySentence(name: name,
                                                                      amount: amount, why: why))
        }
        return .recorded
    }

    /// The receipt image for one request, as a data URL, or nil when it has been cleaned up.
    func paymentProof(_ id: Int) async -> String? {
        guard let s = session, s.access != "demo" else { return nil }
        guard let data = try? await sendPayments(path: "/rest/v1/rpc/get_payment_proof", method: "POST",
                                                 body: ["p_id": id], token: s.access),
              let text = String(data: data, encoding: .utf8)
        else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        return trimmed.hasPrefix("data:image/") ? trimmed : nil
    }

    /// Writes the confirmed payment into the document, once. The row carries the request id, so a
    /// second pass over the same request finds it already there and does nothing.
    @discardableResult
    private func writeConfirmedPayment(_ request: PaymentRequest, amount: Double) async -> Bool {
        guard Config.mayWrite(battalionID: battalionID) else { return false }
        let already = PaymentsEngine.writtenRequestIDs(rawDoc)
        guard !already.contains(request.id) else { return true }
        // the same cap, on the write itself: a confirmation that arrived from anywhere else is not
        // a reason to record money he does not owe
        let owed = BalanceEngine.accounts(doc).rows
            .first { $0.officerID == request.officerRef }?.standing ?? 0
        if let why = PaymentsEngine.collectProblem(standing: owed, amount: amount) {
            error = why
            recordRefused(request: request, amount: amount, owed: owed, why: why)
            return false
        }
        let day = today.isEmpty ? BooksTime.today() : today
        // سداد الطلب كتابة فيها يوم: يوم قبل بداية الفترة بيترفض بنفس جملة المصروف قبل الكتابة
        if let problem = SpendDates.problem(date: day, periodStart: doc.perStart) {
            error = problem
            return false
        }
        let name = request.officerName.isEmpty
            ? (doc.officers.first { $0.id == request.officerRef }?.name ?? "")
            : request.officerName
        return await appendRow("pays",
                               row: PaymentsEngine.payRow(requestID: request.id, officer: request.officerRef,
                                                          amount: amount, day: day,
                                                          id: UUID().uuidString, name: name),
                               log: "سداد مؤكد من " + name + " " + Theme.number(amount) + " (إيصال تحويل)")
    }

    /// A confirmation refused for being more than he owes: kept on the document so المراقبة names
    /// it, and nothing goes into `pays`.
    private func recordRefused(request: PaymentRequest, amount: Double, owed: Double, why: String) {
        let millis = (Date().timeIntervalSince1970 * 1000).rounded()
        _ = request
        let row = PaymentsEngine.overRow(requestID: request.id, officer: request.officerRef,
                                         amount: amount, owed: owed, why: why, at: millis)
        Task { @MainActor in
            _ = await writeDoc("دفعة مرفوضة: " + why) { doc in
                var over = doc["payOver"] as? [[String: Any]] ?? []
                over.append(row)
                doc["payOver"] = over
            }
        }
    }

    private func logRejection(_ request: PaymentRequest, note: String) async {
        guard Config.mayWrite(battalionID: battalionID) else { return }
        let name = request.officerName.isEmpty
            ? (doc.officers.first { $0.id == request.officerRef }?.name ?? "ضابط")
            : request.officerName
        var line = "رفض طلب سداد من " + name + " " + Theme.number(request.amount) + " جنيه (إيصال تحويل)"
        if !note.isEmpty { line += " — " + note }
        _ = await writeDoc("") { doc in
            appendLog(&doc, line)
        }
    }

    /// Anything the server has confirmed that this document has not seen yet — a decision taken on
    /// another device, or a write that failed at the time — is written now, once each.
    func reconcilePayments(_ list: [PaymentRequest]) async {
        guard session != nil, Config.mayWrite(battalionID: battalionID) else { return }
        let me = session?.uid ?? ""
        guard !me.isEmpty else { return }
        let done = PaymentsEngine.writtenRequestIDs(rawDoc)
        let roll = Set(doc.officers.map { $0.id })
        let pending = PaymentsEngine.toReconcile(list, decidedBy: me, alreadyWritten: done,
                                                 officers: roll, now: Date())
        // the confirmed requests this document will never carry are named in the log, once each: a
        // decision the manager took that never landed was silent before this line existed
        let stuck = PaymentsEngine.unwritten(list, decidedBy: me, alreadyWritten: done,
                                             officers: roll, now: Date())
            .filter { !PaymentsEngine.alreadyLogged(rawDoc, id: $0.id) }
        // **نافذة الأربعين بتتسمّى**: الكشف بيجيب آخر ٤٠ طلب بس، وأي سداد أقدم من كده ما بيوصلش
        // للمراجعة دي أصلًا — قبل كده كان بيضيع بلا كلمة (F-PAY-02/03).
        let windowMarker = "كشف طلبات السداد بيشوف آخر"
        let windowNote = PaymentsEngine.windowNote(pageSize: list.count, limit: Self.paymentPageSize)
            .flatMap { PaymentsEngine.alreadyLogged(rawDoc, marker: windowMarker) ? nil : $0 }
        guard !pending.isEmpty || !stuck.isEmpty || windowNote != nil else { return }
        let day = today.isEmpty ? DayText.today() : today
        // a payment confirmed on the server is money in the drawer: both lists are read whole
        // before anything is written, or the write is refused (item 77ب)
        guard var pays = writableRows("pays"), var over = writableRows("payOver") else {
            refuseRowsWrite()
            return
        }
        let label = pending.isEmpty ? "" : "سداد مؤكد من السيرفر: " + String(pending.count)
        // the standings are read here, from the document as the app models it: inside `writeDoc` the
        // document is a `[String: Any]` and the accounts engine reads a `BattalionData`
        let standings = Dictionary(BalanceEngine.accounts(doc).rows.map { ($0.officerID, $0.standing) },
                                   uniquingKeysWith: { first, _ in first })
        _ = await writeDoc(label) { doc in
            for request in pending {
                // what the server confirmed is not automatically what he owes: a row over the cap is
                // recorded as a refusal and left out of the book
                let owed = standings[request.officerRef] ?? 0
                if let why = PaymentsEngine.collectProblem(standing: owed, amount: request.accepted) {
                    over.append(PaymentsEngine.overRow(requestID: request.id,
                                                       officer: request.officerRef,
                                                       amount: request.accepted, owed: owed,
                                                       why: why,
                                                       at: (Date().timeIntervalSince1970 * 1000).rounded()))
                    appendLog(&doc, "دفعة من السيرفر مرفوضة: " + why)
                    continue
                }
                pays.append(PaymentsEngine.payRow(requestID: request.id, officer: request.officerRef,
                                                  amount: request.accepted, day: day,
                                                  id: UUID().uuidString))
            }
            doc["pays"] = pays
            doc["payOver"] = over
            for request in stuck {
                let name = list.first { $0.id == request.id }?.officerName ?? ""
                appendLog(&doc, PaymentsEngine.unwrittenLogLine(request, name: name))
            }
            if let windowNote { appendLog(&doc, windowNote) }
        }
    }
}
