import Foundation

/// A person in the battalion: the account, its role, and the officer it is tied to when it is one.
struct BattalionMember: Decodable, Identifiable {
    let userID: String
    let role: String
    let displayName: String
    let officerRef: String
    /// «active» أو «discharged»: الفصل مابيشيلش الصف، بيعلّم عليه
    let status: String

    var id: String { userID }
    var discharged: Bool { status == "discharged" }

    private enum K: String, CodingKey { case user_id, role, display_name, officer_ref, status }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        userID = (try? c.decodeIfPresent(String.self, forKey: .user_id)) ?? ""
        role = (try? c.decodeIfPresent(String.self, forKey: .role)) ?? ""
        displayName = (try? c.decodeIfPresent(String.self, forKey: .display_name)) ?? ""
        officerRef = (try? c.decodeIfPresent(String.self, forKey: .officer_ref)) ?? ""
        status = (try? c.decodeIfPresent(String.self, forKey: .status)) ?? "active"
    }
}

/// An invite the manager made: one for an officer on the roll, or one for a deputy manager.
struct Invite: Decodable, Identifiable {
    let code: String
    /// officer or deputy
    let kind: String
    let officerRef: String
    let displayName: String

    var id: String { code }

    private enum K: String, CodingKey { case code, kind, officer_ref, display_name }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        code = (try? c.decodeIfPresent(String.self, forKey: .code)) ?? ""
        kind = (try? c.decodeIfPresent(String.self, forKey: .kind)) ?? ""
        officerRef = (try? c.decodeIfPresent(String.self, forKey: .officer_ref)) ?? ""
        displayName = (try? c.decodeIfPresent(String.self, forKey: .display_name)) ?? ""
    }
}

/// A code the platform admin made to open a new battalion, and the battalions he can see.
struct AdminCode: Decodable, Identifiable {
    let code: String
    let note: String
    let usedAt: String?
    let expiresAt: String?
    let battalionName: String

    var id: String { code }

    private enum K: String, CodingKey { case code, note, used_at, expires_at, battalion_name }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        code = (try? c.decodeIfPresent(String.self, forKey: .code)) ?? ""
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
        usedAt = try? c.decodeIfPresent(String.self, forKey: .used_at)
        expiresAt = try? c.decodeIfPresent(String.self, forKey: .expires_at)
        battalionName = (try? c.decodeIfPresent(String.self, forKey: .battalion_name)) ?? ""
    }
}

struct AdminBattalion: Decodable, Identifiable {
    let name: String
    let members: Int
    let createdAt: String

    var id: String { name + createdAt }

    private enum K: String, CodingKey { case name, members, created_at }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        members = (try? c.decodeIfPresent(Int.self, forKey: .members)) ?? 0
        createdAt = (try? c.decodeIfPresent(String.self, forKey: .created_at)) ?? ""
    }
}

/// The rules around invites and members, with the web app's own words: how a code is written and
/// read, what a code has to look like, what an officer's invite says, and who may be removed.
enum InvitesEngine {

    static let codeLength = 12
    static let expiryNote = "الكود مرة واحدة وصالح ١٤ يوم."

    /// What the gate accepts: Arabic digits become Latin, everything that is not a letter or a
    /// digit is dropped, and it is read as capitals — so a pasted code with dashes or spaces works.
    static func normalise(_ raw: String) -> String {
        var out = ""
        for scalar in raw.unicodeScalars {
            if let digit = arabicDigit(scalar) { out.append(digit); continue }
            if CharacterSet.alphanumerics.contains(scalar) {
                out.append(Character(scalar))
            }
        }
        return out.uppercased()
    }

    private static func arabicDigit(_ scalar: Unicode.Scalar) -> Character? {
        let v = scalar.value
        if (0x30...0x39).contains(v) { return Character(String(v - 0x30)) }
        if (0x660...0x669).contains(v) { return Character(String(v - 0x660)) }
        if (0x6F0...0x6F9).contains(v) { return Character(String(v - 0x6F0)) }
        return nil
    }

    /// Why this code cannot be sent, or nil when it can.
    static func codeProblem(_ raw: String) -> String? {
        let code = normalise(raw)
        guard code.count == codeLength else {
            return "الكود لازم يكون ١٢ حرف ورقم، والمكتوب " + String(code.count)
                + ". اتأكد منه (تقدر تلصقه بدل ما تكتبه)"
        }
        return nil
    }

    /// The code as it is shown to him: groups of four, which is how the web app prints it.
    static func display(_ code: String) -> String {
        let clean = normalise(code)
        var parts: [String] = []
        var index = clean.startIndex
        while index < clean.endIndex {
            let end = clean.index(index, offsetBy: 4, limitedBy: clean.endIndex) ?? clean.endIndex
            parts.append(String(clean[index..<end]))
            index = end
        }
        return parts.joined(separator: "-")
    }

    /// What the manager's list says about one officer.
    static func officerState(registered: Bool, invite: Invite?) -> String {
        if registered { return "✓ مسجّل بالتطبيق" }
        if let invite { return display(invite.code) }
        return "لسه ما اتدعاش"
    }

    /// Why this member cannot be removed, or nil when they can. Who may touch whom is `Authority`'s
    /// call — one place for it — and a member tied to an officer goes through that officer's
    /// departure, so his money is settled before the account is cut loose.
    static func dischargeProblem(actor: String?, role: String, linkedOfficer: Bool,
                                 found: Bool) -> String? {
        if !found { return rosterMissing }
        if let problem = Authority.dischargeProblem(actor: actor, target: role) { return problem }
        if linkedOfficer {
            return "العضو ده مربوط بضابط في الميس. سجّل إنه مشي من شاشة الضباط الأول، عشان حسابه يتقفل صح، وبعدها افصله من هنا."
        }
        return nil
    }

    /// Said instead of removing anybody when the member list could not be read. A failed read used to
    /// fall through as an empty role, which read as "no reason to refuse", and the removal went ahead
    /// on a member nobody had actually seen.
    static let rosterMissing = "مش عارفين نجيب قايمة الأعضاء دلوقتي، فمش هنفصل حد من غير ما نشوفه. اسحب الشاشة وجرّب تاني."

    /// The member the row was for is not in the list the server returned.
    static let memberNotFound = "العضو ده مش في قايمة الكتيبة دلوقتي. اسحب الشاشة وجرّب تاني."

    /// Why a joined officer's account is not cut from the members screen: it is tied to an officer
    /// on the roll, and cutting it loose before his money is settled loses what he owes and what he
    /// is owed. Said on the row instead of offering a button that would refuse.
    static let linkedAccountNote = "الفصل مش من هنا: حسابه مربوط بضابط في الميس، وفصله قبل ما تتسوّى فلوسه بيضيّع اللي عليه واللي له."

    /// ١٤٥ — القسم الفاضي في شاشة المسؤولين. القسم نفسه بقى مايختفيش، والسطر ده بيقول ليه فاضي.
    static let noAdminsNote = "مفيش نواب مسؤولين لسه. تقدر تدعو واحد من هنا."

    /// Said on a row the caller is not allowed to touch at all.
    static let ownerOnlyNote = Authority.notManager

    /// اسم النائب: مكتوب، ومش مكرر على نائب موجود ولا على دعوة نائب مفتوحة. المقارنة بعد التطبيع،
    /// فمسافة زيادة أو حرف كبير مش بيخلوا الاسم جديد، والاسم ده اللي المسؤول هيدوّر بيه بعدين.
    static func deputyNameProblem(_ name: String, taken: [String]) -> String? {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if n.count < 3 { return "اكتب اسم النائب." }
        let key = normaliseName(n)
        if taken.contains(where: { normaliseName($0) == key }) {
            return "فيه نائب بالاسم ده بالفعل. لو ده شخص تاني، زوّد حاجة تفرّقه."
        }
        return nil
    }

    /// دعوة النائب مربوطة برقم ضابط من قايمة الضباط، زي دعوة الضابط بالظبط: مفيش دعوة نائب بلا
    /// رقم، والرقم لازم يكون في سجل الضباط. الداتابيز بترفض دعوة نائب بلا رقم، فالشاشة ماتبعتش
    /// واحدة وهي عارفة إنها هترفض.
    static func deputyLinkProblem(_ ref: String, officerIDs: [String]) -> String? {
        let trimmed = ref.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "اختار الضابط اللي النائب هيتربط بيه." }
        if !officerIDs.contains(trimmed) { return "الرقم ده مش في قايمة الضباط." }
        return nil
    }

    /// سطر العضو: هو مربوط بأنهي ضابط. الرقم مابيتعرضش، الاسم بس. ولو الرقم مش في القايمة،
    /// السطر بيقول كده — الربط المكسور باين أحسن من سطر فاضي.
    static func linkedOfficerLabel(_ officerName: String?, hasRef: Bool) -> String? {
        if !hasRef { return nil }
        guard let name = officerName, !name.isEmpty else {
            return "مربوط برقم مش في قايمة الضباط"
        }
        return "مربوط بضابط: " + name
    }

    /// سطر دعوة النائب: مين الضابط اللي هيتربط بيه. الدعوة القديمة اللي بلا رقم بتقول كده
    /// بصراحة بدل ما تسيب سطر فاضي.
    static func deputyLinkLabel(_ officerName: String?) -> String {
        guard let name = officerName, !name.isEmpty else { return "مش مربوطة بضابط — تتلغي وتتعمل من جديد" }
        return "مربوطة بضابط: " + name
    }

    static func normaliseName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .lowercased()
    }

    /// إلغاء كود أو دعوة بيقفل باب مش بيرجع: اللي دخل بالكود خلاص دخل، واللي عنده الكود مش هيعرف
    /// يستخدمه تاني. فالسؤال بيقول إيه اللي هيتلغي قبل ما يتلغي.
    static func revokeQuestion(_ what: String) -> String {
        "تلغي " + what + "؟ الإلغاء ما بيرجعش."
    }

    static func dischargeQuestion(_ name: String) -> String {
        "فصل " + name + " من الكتيبة؟"
    }

    /// Where a code stands, the admin panel's own three answers.
    static func adminState(usedAt: String?, expiresAt: String?, now: Date) -> String {
        if let usedAt, !usedAt.isEmpty { return "مستخدم" }
        // A code with no expiry date written on it has not expired: the server keeps accepting it,
        // so calling it «منتهي» told the manager a live code was dead. Only a date that is actually
        // in the past makes it expired.
        guard let expiresAt, let at = PaymentsEngine.millis(expiresAt) else { return "متاح" }
        return at >= now.timeIntervalSince1970 * 1000 ? "متاح" : "منتهي"
    }

    static func roleLabel(_ role: String) -> String {
        switch role {
        case "owner": return "مالك"
        case "deputy": return "نائب"
        case "officer": return "ضابط"
        default: return role
        }
    }

    // MARK: رسايل الرفض

    /// السياق اللي الرفض جه منه. نفس المفتاح بيتقال بجملتين مختلفتين: اللي بيحاول **ينضم** برقم
    /// متاخد مش شغلته إنه يفصل حد، واللي **بيصدر** دعوة لازم يعرف إن الحساب القديم يتفصل الأول
    /// وإن الدعوة تتكرر بعدها. ومن غير السياق الاتنين كانوا بياخدوا جملة واحدة مكتوبة من ناحية
    /// اللي بينضم.
    enum TeamContext: Equatable {
        case other
        /// إصدار دعوة، بالنوع اللي السيرفر استلمه: نائب ولا ضابط
        case issue(kind: String)
        /// محاولة انضمام بكود
        case join
    }

    /// The Arabic sentence behind a refused team call. A refusal the app shows in English is a
    /// defect in its own right, so this lives here where a test can reach it.
    static func teamMessage(_ text: String, context: TeamContext = .other) -> String {
        if text.contains("forbidden") { return "مش مسموح بالحاجة دي من حسابك. كلّم مسؤول الكتيبة." }
        if text.contains("not_owner") { return "الدعوة دي للمالك بس." }
        if text.contains("not_manager") { return "ده للمسؤول بس." }
        if text.contains("already") { return "الكود ده اتستخدم قبل كده." }
        if text.contains("expired") { return "الكود ده انتهت صلاحيته. اطلب كود جديد." }
        if let line = officerLinkProblem(text, context: context) { return line }
        if let line = stillAttached(text) { return line }
        if text.contains("owner") {
            return dischargeProblem(actor: Authority.owner, role: "owner",
                                                  linkedOfficer: false, found: true)
                ?? plainServerMessage(text)
        }
        return plainServerMessage(text)
    }

    /// رفضات الربط برقم الضابط: السيرفر بيبعت المفتاح وراه اسم أو نوع، والتطبيق بيقول السبب
    /// بالعربي بدل ما يطبع المفتاح. الرسايل دي بتظهر للضابط اللي بيحاول ينضم وللمسؤول اللي بيصدر
    /// دعوة، والاتنين محتاجين يعرفوا يعملوا إيه، مش اسم الخطأ.
    static func officerLinkProblem(_ text: String, context: TeamContext = .other) -> String? {
        // المفتاح ممكن يجي بالاسم أو من غيره، وبالنقطتين أو من غيرهم. الحالة اللي من غير اسم
        // كانت بتفلت لـ`plainServerMessage` وتطبع `officer_taken` خام على الشاشة، لأن النص
        // من غير نقطتين مش شكله مفتاح.
        if text.contains("officer_taken") {
            let name = value(after: "officer_taken:", in: text) ?? ""
            let who = name.isEmpty ? "" : " (" + name + ")"
            let head = "الرقم اللي في الدعوة متاخد على حساب تاني شغّال في الكتيبة" + who
                + ". لازم الحساب القديم يتفصل الأول"
            switch context {
            case .join:
                return head + "، وبعدها انضم بالكود."
            case .issue(let kind):
                let what = kind == "deputy" ? "دعوة نائب" : "دعوة ضابط"
                return head + "، وبعدها ينفع تعمل " + what + " جديدة."
            case .other:
                return head + "."
            }
        }
        if text.contains("officer_link_missing") {
            return "الدعوة دي مش مربوطة برقم ضابط، ومش هتشتغل. اطلب من المسؤول كود جديد مربوط برقم."
        }
        if text.contains("officer_not_in_battalion") {
            return "الرقم اللي في الدعوة مش في قايمة ضباط الكتيبة. اطلب من المسؤول كود جديد."
        }
        if text.contains("invite_needs_officer_ref") {
            return "دعوة النائب لازم تكون مربوطة برقم ضابط من القايمة. اختار الضابط وأعد الإرسال."
        }
        if text.contains("battalion_invite_has_officer_ref") {
            return "دعوة الكتيبة مش بتربط برقم ضابط. شيل الرقم وأعد الإرسال."
        }
        if text.contains("deputy_has_officer_ref") {
            return "دعوة النائب مش بتربط برقم في النسخة القديمة. اطلب من المسؤول كود جديد."
        }
        if text.contains("officer_ref_duplicates") {
            return "فيه رقم ضابط على أكتر من حساب في الكتيبة. المسؤول لازم يفصل الحساب الزيادة الأول."
        }
        return nil
    }

    /// القيمة اللي بعد مفتاح في رسالة السيرفر، لحد علامة اقتباس أو آخر النص.
    static func value(after key: String, in text: String) -> String? {
        guard let range = text.range(of: key) else { return nil }
        let rest = text[range.upperBound...]
        let body = rest.split(separator: "\"", maxSplits: 1, omittingEmptySubsequences: false).first
            .map(String.init) ?? String(rest)
        return body.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// `still_attached:<battalion>:<manager>:<phone>` — the caller is already an active member of a
    /// battalion, so `join_with_code` refuses before it even looks at the code. The server carries
    /// the battalion, the manager and his number in the error so the app can say the true thing
    /// instead of printing the key: a man who is already in a battalion was being told his code was
    /// wrong, which sends him to the manager for a new code he does not need.
    static func stillAttached(_ text: String) -> String? {
        guard let range = text.range(of: "still_attached:") else { return nil }
        let rest = text[range.upperBound...]
        let body = rest.split(separator: "\"", maxSplits: 1, omittingEmptySubsequences: false).first
        let fields = (body.map(String.init) ?? String(rest))
            .split(separator: ":", omittingEmptySubsequences: false)
            .map(String.init)
        let battalion = fields.count > 0 ? fields[0] : ""
        let manager = fields.count > 1 ? fields[1] : ""
        let phone = fields.count > 2 ? fields[2] : ""
        var line = "انت لسه في كتيبة " + battalion
        if !manager.isEmpty { line += "، والمسؤول " + manager }
        if !phone.isEmpty { line += " على " + phone }
        line += ". حسابك لازم يتفصل من الكتيبة دي الأول، وبعدها انضم بالكود."
        return line
    }

    /// The last resort: the server's own sentence, never its raw body and never a bare key. A
    /// message shaped like `some_code:extra` is a key the app has no words for, and printing it puts
    /// a server identifier on his screen.
    static func plainServerMessage(_ text: String) -> String {
        let body = messageField(text) ?? text
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "مش عارف أوصل للسيرفر دلوقتي." }
        let head = trimmed.split(separator: ":", maxSplits: 1).first.map(String.init) ?? trimmed
        let looksLikeAKey = trimmed.contains(":") && head.allSatisfy { $0.isASCII && ($0.isLetter || $0 == "_") }
        if looksLikeAKey {
            return "السيرفر رفض الطلب، والسبب مش مفهوم للتطبيق. جرّب تاني، ولو فضل كده كلّم المسؤول."
        }
        return trimmed
    }

    /// The `message` field of a PostgREST error body, when the body is one.
    static func messageField(_ text: String) -> String? {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let message = object["message"] as? String
        else { return nil }
        return message
    }
}
