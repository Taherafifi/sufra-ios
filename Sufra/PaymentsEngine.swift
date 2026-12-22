import Foundation

/// طلب سداد بإيصال تحويل, as the server keeps it. The app never invents one of these: the officer
/// submits it, the manager decides it, and the document only learns the decision once it is made.
struct PaymentRequest: Decodable, Identifiable {
    /// the server's own id, which is what every decision and cancellation names
    let id: Int
    let userID: String
    let officerRef: String
    let officerName: String
    let amount: Double
    let note: String
    /// pending, confirmed, rejected, cancelled
    let status: String
    let createdAt: String
    let decidedAt: String?
    let decidedBy: String?
    let confirmedAmount: Double?
    let decisionNote: String

    private enum K: String, CodingKey {
        case id, user_id, officer_ref, officer_name, amount, note, status
        case created_at, decided_at, decided_by, confirmed_amount, decision_note
    }

    init(id: Int, userID: String, officerRef: String, officerName: String, amount: Double,
         note: String, status: String, createdAt: String, decidedAt: String? = nil,
         decidedBy: String? = nil, confirmedAmount: Double? = nil, decisionNote: String = "") {
        self.id = id
        self.userID = userID
        self.officerRef = officerRef
        self.officerName = officerName
        self.amount = amount
        self.note = note
        self.status = status
        self.createdAt = createdAt
        self.decidedAt = decidedAt
        self.decidedBy = decidedBy
        self.confirmedAmount = confirmedAmount
        self.decisionNote = decisionNote
    }

    /// The same request after the demo battalion decided it. A demo has no server, so the list the
    /// screen reads back is the only thing that can change: without this the row stays in «مستني
    /// قرارك» after the decision, and a dead button looks like a working one (٢٦١).
    func decided(_ newStatus: String, amount confirmed: Double? = nil, note: String = "") -> PaymentRequest {
        PaymentRequest(id: id, userID: userID, officerRef: officerRef, officerName: officerName,
                       amount: amount, note: self.note, status: newStatus, createdAt: createdAt,
                       decidedAt: ISO8601DateFormatter().string(from: Date()),
                       decidedBy: nil, confirmedAmount: confirmed, decisionNote: note)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(Int.self, forKey: .id)) ?? 0
        userID = (try? c.decodeIfPresent(String.self, forKey: .user_id)) ?? ""
        officerRef = (try? c.decodeIfPresent(String.self, forKey: .officer_ref)) ?? ""
        officerName = (try? c.decodeIfPresent(String.self, forKey: .officer_name)) ?? ""
        amount = (try? c.decodeIfPresent(Double.self, forKey: .amount)) ?? 0
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
        status = (try? c.decodeIfPresent(String.self, forKey: .status)) ?? ""
        createdAt = (try? c.decodeIfPresent(String.self, forKey: .created_at)) ?? ""
        decidedAt = try? c.decodeIfPresent(String.self, forKey: .decided_at)
        decidedBy = try? c.decodeIfPresent(String.self, forKey: .decided_by)
        confirmedAmount = try? c.decodeIfPresent(Double.self, forKey: .confirmed_amount)
        decisionNote = (try? c.decodeIfPresent(String.self, forKey: .decision_note)) ?? ""
    }

    var isPending: Bool { status == "pending" }
    /// what the manager actually accepted, when it differs from what was asked
    var accepted: Double { confirmedAmount ?? amount }
}

/// The rules around a payment request: what may be submitted, what a decision needs, the key that
/// stops a double submit, and the row the document gets once a request is confirmed. The web app's
/// prSend / prConfirm / prReject / addReqPay / prRecon, with the same refusals in the same words.
enum PaymentsEngine {

    // MARK: submitting

    /// ١٦٤ — ترجمة خطأ السيرفر لرسالة. كلمة expired لوحدها مش معناها إن صورة الإيصال اتمسحت:
    /// الجلسة والتوكن بيرجعوا بنفس الكلمة، والرسالة كانت بتكدب على الضابط. الصورة بتتقال بس لما
    /// الخطأ نفسه عن الإيصال.
    static func serverMessage(_ text: String) -> String {
        if text.contains("duplicate") || text.contains("p_key") {
            return "الطلب ده اتبعت قبل كده، ومش هيتحسب مرتين. استنى قرار المسؤول."
        }
        if text.contains("not_pending") { return notPending }
        if text.contains("not_manager") { return notManager }
        if text.contains("proof") || text.contains("receipt") {
            return "الصورة اتمسحت (بتتمسح بعد ٧ أيام من رفعها)"
        }
        if text.contains("expired") || text.contains("jwt") || text.contains("token") {
            return "الجلسة انتهت صلاحيتها. سجّل دخول تاني وجرّب."
        }
        return text.isEmpty ? "مش عارف أوصل للسيرفر دلوقتي." : text
    }

    static let needAmount = "اكتب المبلغ"
    static let needProof = "ارفع صورة إثبات التحويل"
    static let sent = "اتبعت للمسؤول، وهتشوف حالته هنا."

    /// Why a request cannot be sent, or nil when it can.
    /// اللي الضابط بيشوفه من طلبات السداد: طلباته هو. المسؤول بيشوف طلبات الكتيبة كلها عشان
    /// يقرر فيها. النداء بيجيب الجدول كله وRLS هي اللي بتحدد، فلو سياسة القراءة واسعة الضابط
    /// كان بيشوف طلبات زمايله.
    static func visible(_ rows: [PaymentRequest], myID: String, isManager: Bool) -> [PaymentRequest] {
        if isManager { return rows }
        return rows.filter { $0.userID == myID }
    }

    /// `standing` is what he still owes: a request for more than that asks the mess to hold money
    /// for a man who does not owe it, and the extra would land as credit — an advance, which is
    /// refused on every path.
    static func submitProblem(amount: Double, hasProof: Bool, standing: Double) -> String? {
        if !(amount > 0) { return needAmount }
        if !hasProof { return needProof }
        return collectProblem(standing: standing, amount: amount)
    }

    /// The row a payment leaves behind when it is refused for being more than the man owes, so the
    /// money is named on a screen instead of disappearing. Nothing is written to `pays` for it.
    static func overRow(requestID: Int, officer: String, amount: Double, owed: Double,
                        why: String, at millis: Double) -> [String: Any] {
        ["id": "over:" + String(requestID) + ":" + String(Int(millis)),
         "req": requestID,
         "o": officer,
         "a": (amount * 100).rounded() / 100,
         "owed": (owed * 100).rounded() / 100,
         "why": why,
         "at": millis]
    }

    /// The idempotency key the server uses to recognise the same submit twice. It is built from a
    /// nonce for this form, the amount, the length and a hash of the proof, and the note's length,
    /// so pressing send twice — or losing the answer and sending again — carries the same key and
    /// cannot charge the man twice.
    static func key(amount: Double, note: String, proof: String, nonce: String) -> String {
        var hash: UInt32 = 5381
        let scalars = Array(proof.unicodeScalars)
        var i = 0
        while i < scalars.count {
            hash = (hash &* 33) ^ UInt32(scalars[i].value)
            i += 97
        }
        let amountText = amount == amount.rounded() ? String(Int(amount)) : String(amount)
        return "k" + nonce + "-" + amountText + "-"
            + String(proof.count, radix: 36) + String(hash, radix: 36) + "-"
            + String(note.count, radix: 36)
    }

    /// A fresh nonce for one form, the web's PR.nonce.
    static func nonce() -> String {
        "n" + String(Int(Date().timeIntervalSince1970 * 1000), radix: 36)
            + String(UUID().uuidString.prefix(5)).lowercased()
    }

    // MARK: deciding

    static let notPending = "الطلب ده مش منتظر قرار."
    static let notManager = "القرار للمسؤول بس."
    static let officerGone = "الضابط ده مش موجود في الميس حاليا"
    static let badAmount = "مبلغ غلط"
    static let closedAccount = "حسابه اتقفل بتصفية مدفوعة، والفلوس اتحركت وقتها. الدفعة دلوقتي بتتحسب على حساب مقفول: الخزنة بتتحرك وحسابه بيفضل صفر."

    /// Why this manager cannot decide this request, or nil when they can. A decision is only ever
    /// possible once: the request has to still be pending, the decider has to be the manager, and
    /// the man it belongs to has to still be on the roll — and his account has to still be open.
    /// A man whose settle is paid left the roll and his account was zeroed by the settle: approving
    /// a request for him moves the drawer and lands on an account nobody reads any more.
    static func decisionProblem(_ request: PaymentRequest?, officerExists: Bool, isManager: Bool,
                                approving: Bool, amount: Double, closed: Bool = false) -> String? {
        guard let request else { return notPending }
        if !request.isPending { return notPending }
        if !isManager { return notManager }
        if !officerExists { return officerGone }
        if approving && closed { return closedAccount }
        if approving && !(amount > 0) { return badAmount }
        return nil
    }

    // MARK: what the document gets

    /// The `pays` row a confirmed request writes, the web's addReqPay. `req` is the server id, so
    /// the same request can never be written twice.
    static func payRow(requestID: Int, officer: String, amount: Double, day: String,
                       id: String, name: String = "", at millis: Double? = nil) -> [String: Any] {
        // the same row a settle and a collection write: a name on it and the instant it was taken,
        // so the receipt reads as a man's payment and orders against the rest of the day
        var row = SettleEngine.paymentRow(officerID: officer, name: name, amount: amount, date: day,
                                          receivedBy: "الخزنة", id: id,
                                          at: millis ?? (Date().timeIntervalSince1970 * 1000).rounded())
        row["req"] = requestID
        return row
    }

    /// Which confirmed requests still owe the document a `pays` row: confirmed, decided by this
    /// manager, not already written, the officer still on the roll, and decided within sixty days.
    /// The web's prRecon, which is what makes a decision taken on another device land here too.
    static func toReconcile(_ list: [PaymentRequest], decidedBy me: String,
                            alreadyWritten: Set<Int>, officers: Set<String>,
                            now: Date) -> [PaymentRequest] {
        list.filter { request in
            guard request.status == "confirmed" else { return false }
            guard request.decidedBy == me else { return false }
            guard !alreadyWritten.contains(request.id) else { return false }
            guard officers.contains(request.officerRef) else { return false }
            guard let at = millis(request.decidedAt) else { return false }
            return now.timeIntervalSince1970 * 1000 - at < 60 * 24 * 60 * 60 * 1000
        }
    }

    /// A confirmed request the document will never carry, and why: the money is on the officer's
    /// account in the server's view and not in the books, and until now nothing said so.
    struct UnwrittenRequest {
        let id: Int
        let officer: String
        let amount: Double
        let reason: String
    }

    /// Every confirmed request that `toReconcile` leaves behind, each with the reason it is left
    /// behind. The same rules, read the other way round: what is not written is named.
    static func unwritten(_ list: [PaymentRequest], decidedBy me: String,
                          alreadyWritten: Set<Int>, officers: Set<String>,
                          now: Date) -> [UnwrittenRequest] {
        list.compactMap { request in
            guard request.status == "confirmed" else { return nil }
            guard !alreadyWritten.contains(request.id) else { return nil }
            if request.decidedBy != me {
                return UnwrittenRequest(id: request.id, officer: request.officerRef,
                                        amount: request.accepted,
                                        reason: "اتأكد من مسؤول تاني، مش من الجهاز ده")
            }
            if !officers.contains(request.officerRef) {
                return UnwrittenRequest(id: request.id, officer: request.officerRef,
                                        amount: request.accepted,
                                        reason: "الضابط مش على الكشف")
            }
            guard let at = millis(request.decidedAt) else {
                return UnwrittenRequest(id: request.id, officer: request.officerRef,
                                        amount: request.accepted,
                                        reason: "القرار من غير وقت")
            }
            if now.timeIntervalSince1970 * 1000 - at >= 60 * 24 * 60 * 60 * 1000 {
                return UnwrittenRequest(id: request.id, officer: request.officerRef,
                                        amount: request.accepted,
                                        reason: "فات عليه ٦٠ يوم")
            }
            return nil
        }
    }

    /// The line the log carries, so a confirmed payment that never reached the books can be found
    /// later instead of being silent.
    static func unwrittenLogLine(_ request: UnwrittenRequest, name: String) -> String {
        let who = name.trimmingCharacters(in: .whitespaces)
        return "طلب سداد مؤكد #" + String(request.id) + (who.isEmpty ? " " : " لـ" + who + " ")
            + NumberText.plain(request.amount) + " جنيه ما اتسجلش: " + request.reason
    }

    /// Whether the log already carries this request, so a screen that reconciles on every visit does
    /// not write the same line again each time.
    static func alreadyLogged(_ raw: [String: Any], id: Int) -> Bool {
        let log = raw["log"] as? [[String: Any]] ?? []
        let marker = "#" + String(id) + " "
        return log.contains { (($0["a"] as? String) ?? "").contains(marker) }
    }

    /// نتيجة قرار السداد: السيرفر قال آه، والمستند سجّل ولا لأ — الاتنين مش حاجة واحدة.
    ///
    /// قبل كده `decidePayment` كانت بترجّع `true` مهما حصل لكتابة المستند، فالشاشة كانت بتقول
    /// «اتسجّل سداد …» والدفتر مالوش فيه سطر (F-PAY-01).
    enum DecisionOutcome: Equatable {
        /// القرار اتسجل على السيرفر، والسداد بقى سطر في `pays`.
        case recorded
        /// القرار اتسجل على السيرفر، والمستند ماسجّلش. الجملة بتقول كده وبتقول اللي بعده.
        case confirmedOnly(String)
        /// القرار ما اتسجلش على السيرفر، والجملة في `error`.
        case refused
    }

    /// جملة «اتأكد على السيرفر ومستندش»: بتسمّي الاسم والمبلغ والسبب، وبتقول إن المتوقع إيه.
    static func confirmedOnlySentence(name: String, amount: Double, why: String) -> String {
        let who = name.trimmingCharacters(in: .whitespaces)
        return "القرار اتسجل على السيرفر: سداد "
            + NumberText.plain(amount) + " جنيه" + (who.isEmpty ? "" : " لـ " + who)
            + ". بس المستند ماسجّلش السطر في الدفتر" + (why.isEmpty ? "" : " (" + why + ")")
            + " — هيظهر في المراجعة أول ما الشبكة ترجع، ومتكررش القرار."
    }

    /// جملة نافذة الأربعين: الكشف بيشوف آخر ٤٠ طلب بس، واللي أقدم من كده بيتحسب مفقود بلا تسمية.
    ///
    /// البريف (F-PAY-02/03): «الخروج من الأربعين فقد صامت بلا تسمية» — فاللي بيتغيّر إنه بقى
    /// **مسمّى**، مرة واحدة في السجل، بدل ما يفضل ساكت.
    static func windowNote(pageSize: Int, limit: Int) -> String? {
        guard limit > 0, pageSize >= limit else { return nil }
        return "كشف طلبات السداد بيشوف آخر " + String(limit) + " طلب بس. أي سداد أتأكد قبل كده "
            + "على جهاز تاني ومش مسجّل في الدفتر مش هيظهر في المراجعة دي — راجعه من جهاز المسؤول "
            + "اللي أكّده، أو من الأرشيف لو الشهر اتقفل."
    }

    /// نفس `alreadyLogged` بس لماركر نصي، عشان سطر واحد يتكتب مرة واحدة.
    static func alreadyLogged(_ raw: [String: Any], marker: String) -> Bool {
        guard !marker.isEmpty else { return false }
        let log = raw["log"] as? [[String: Any]] ?? []
        return log.contains { (($0["a"] as? String) ?? "").contains(marker) }
    }

    /// Why a collection cannot be recorded, or nil when it can.
    ///
    /// The cap is what he actually has standing between him and the mess: a payment larger than that
    /// takes money for an account that does not owe it, and the difference then sits on no screen.
    /// `standing` is the same figure الضباط and التصفية print for him.
    static func collectProblem(standing: Double, amount: Double) -> String? {
        guard amount > 0.005 else { return "اكتب مبلغ أكبر من صفر" }
        guard standing > 0.005 else {
            return "مفيش عليه حاجة تتحصّل — اللي بينه وبين الميس " + NumberText.plain(standing) + " جنيه."
        }
        guard amount <= standing + 0.005 else {
            return "المبلغ أكبر من اللي عليه: " + NumberText.plain(standing) + " جنيه بس."
        }
        return nil
    }

    /// The ids already written into the document: the `req` on its payment rows, and the register
    /// a month close leaves behind. The close clears `pays` while the server still holds the
    /// request, so without the register the next reconcile would write the same money again.
    static func writtenRequestIDs(_ raw: [String: Any]) -> Set<Int> {
        var ids: Set<Int> = []
        for row in (raw["pays"] as? [[String: Any]]) ?? [] {
            if let id = requestID(row["req"]) { ids.insert(id) }
        }
        for value in (raw["reqDone"] as? [Any]) ?? [] {
            if let id = requestID(value) { ids.insert(id) }
        }
        return ids
    }

    /// The register the month close writes before it clears the month's payments: every request id
    /// the month paid, kept so the same money is not written a second time in the new month.
    static func carriedRequestIDs(_ raw: [String: Any]) -> [Any] {
        var done = (raw["reqDone"] as? [Any]) ?? []
        var seen = Set(done.compactMap { requestID($0) })
        for id in writtenRequestIDs(raw).sorted() where !seen.contains(id) {
            done.append(id)
            seen.insert(id)
        }
        return done
    }

    private static func requestID(_ value: Any?) -> Int? {
        if let n = value as? NSNumber { return n.intValue }
        if let s = value as? String, let n = Int(s) { return n }
        return nil
    }

    // MARK: what he is told

    static func label(_ status: String) -> String {
        switch status {
        case "pending": return "منتظر التأكيد"
        case "confirmed": return "✓ اتأكد"
        case "rejected": return "✕ مرفوض"
        case "cancelled": return "ملغي"
        default: return status
        }
    }

    static func confirmedLine(_ request: PaymentRequest) -> String {
        "✓ اتأكد طلب سدادك: " + NumberText.plain(request.accepted) + " جنيه"
    }

    static func rejectedLine(_ request: PaymentRequest) -> String {
        "✕ اترفض طلب سدادك: " + NumberText.plain(request.amount) + " جنيه"
    }

    static func millis(_ iso: String?) -> Double? {
        guard let iso, !iso.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = formatter.date(from: iso) { return d.timeIntervalSince1970 * 1000 }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: iso).map { $0.timeIntervalSince1970 * 1000 }
    }
}

extension PaymentsEngine {

    /// A collection's rows written into the document — once, whatever the button does.
    ///
    /// `batch` is the collection's own key, made once for the form and kept until it is written. The
    /// row ids are `collect:<batch>:<officer>`, so a second press of the same form finds its rows
    /// already there and writes nothing: the same pounds cannot land twice because a finger slipped.
    static func collected(_ raw: [String: Any], batch: String, rows: [(officer: String, name: String, amount: Double)],
                          day: String, receiver: String) -> (doc: [String: Any], written: Int) {
        var out = raw
        let result = collectedRows(out["pays"] as? [[String: Any]] ?? [], batch: batch, rows: rows,
                                   day: day, receiver: receiver)
        out["pays"] = result.rows
        return (out, result.written)
    }

    /// The same, on the payments list itself — for a screen that reads that list through its own
    /// guarded reader before it writes (a list with an entry nobody can read is not written over).
    /// One place decides what a collection writes, whichever way the list reached it.
    static func collectedRows(_ pays: [[String: Any]], batch: String,
                              rows: [(officer: String, name: String, amount: Double)],
                              day: String, receiver: String) -> (rows: [[String: Any]], written: Int) {
        var out = pays
        let taken = Set(out.compactMap { $0["id"] as? String })
        var written = 0
        for row in rows {
            let id = "collect:" + batch + ":" + row.officer
            guard !taken.contains(id) else { continue }
            out.append(SettleEngine.paymentRow(officerID: row.officer, name: row.name,
                                               amount: row.amount, date: day,
                                               receivedBy: receiver, id: id))
            written += 1
        }
        return (out, written)
    }
}
