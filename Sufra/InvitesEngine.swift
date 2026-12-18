import Foundation

/// A person in the battalion: the account, its role, and the officer it is tied to when it is one.
struct BattalionMember: Decodable, Identifiable {
    let userID: String
    let role: String
    let displayName: String
    let officerRef: String

    var id: String { userID }

    private enum K: String, CodingKey { case user_id, role, display_name, officer_ref }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        userID = (try? c.decodeIfPresent(String.self, forKey: .user_id)) ?? ""
        role = (try? c.decodeIfPresent(String.self, forKey: .role)) ?? ""
        displayName = (try? c.decodeIfPresent(String.self, forKey: .display_name)) ?? ""
        officerRef = (try? c.decodeIfPresent(String.self, forKey: .officer_ref)) ?? ""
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

    /// Why this member cannot be removed, or nil when they can. The owner is never removed, and a
    /// member tied to an officer goes through that officer's departure, so his money is settled
    /// before the account is cut loose.
    static func dischargeProblem(role: String, linkedOfficer: Bool, found: Bool) -> String? {
        if !found { return rosterMissing }
        if role == "owner" { return "صاحب الكتيبة مش بيتفصل." }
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

    /// A deputy is removed by the battalion owner, the way the screen has always gated it.
    static let ownerOnlyNote = "الفصل بيتعمل من صاحب الكتيبة."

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
}
