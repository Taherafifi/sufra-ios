import Foundation

/// One line in the battalion chat.
struct ChatMessage: Decodable, Identifiable {
    let id: Double
    let userID: String
    let senderName: String
    let body: String
    let createdAt: String
    let deleted: Bool
    let kind: String
    let replyTo: Double?
    /// the user ids this line names with an @
    let mentions: [String]

    private enum K: String, CodingKey {
        case id, user_id, sender_name, body, created_at, deleted_at, kind, reply_to, mentions
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(Double.self, forKey: .id)) ?? 0
        userID = (try? c.decodeIfPresent(String.self, forKey: .user_id)) ?? ""
        senderName = (try? c.decodeIfPresent(String.self, forKey: .sender_name)) ?? ""
        body = (try? c.decodeIfPresent(String.self, forKey: .body)) ?? ""
        createdAt = (try? c.decodeIfPresent(String.self, forKey: .created_at)) ?? ""
        deleted = ((try? c.decodeIfPresent(String.self, forKey: .deleted_at)) ?? nil) != nil
        kind = (try? c.decodeIfPresent(String.self, forKey: .kind)) ?? ""
        replyTo = try? c.decodeIfPresent(Double.self, forKey: .reply_to)
        mentions = (try? c.decodeIfPresent([String].self, forKey: .mentions)) ?? []
    }
}

/// What the server knows about one member's reading: `rid` is the newest line they have read,
/// `did` the newest that reached them.
struct ChatReceipt: Decodable {
    let userID: String
    let displayName: String
    let role: String
    let rid: Double
    let did: Double

    private enum K: String, CodingKey { case user_id, display_name, role, rid, did }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        userID = (try? c.decodeIfPresent(String.self, forKey: .user_id)) ?? ""
        displayName = (try? c.decodeIfPresent(String.self, forKey: .display_name)) ?? ""
        role = (try? c.decodeIfPresent(String.self, forKey: .role)) ?? ""
        rid = (try? c.decodeIfPresent(Double.self, forKey: .rid)) ?? 0
        did = (try? c.decodeIfPresent(Double.self, forKey: .did)) ?? 0
    }
}

struct ChatMember: Decodable, Identifiable {
    let userID: String
    let displayName: String
    let role: String
    let muted: Bool
    /// «discharged» يعني مفصول: اسمه ورسايله بيفضلوا، بس مفيش حركة عليه
    let status: String

    var id: String { userID }
    var discharged: Bool { status == "discharged" }

    private enum K: String, CodingKey { case user_id, display_name, role, muted, status }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        userID = (try? c.decodeIfPresent(String.self, forKey: .user_id)) ?? ""
        displayName = (try? c.decodeIfPresent(String.self, forKey: .display_name)) ?? ""
        role = (try? c.decodeIfPresent(String.self, forKey: .role)) ?? ""
        muted = (try? c.decodeIfPresent(Bool.self, forKey: .muted)) ?? false
        // الردود القديمة مابتعرفش status: الناقص معناه عضو شغال، مش مفصول
        status = (try? c.decodeIfPresent(String.self, forKey: .status)) ?? "active"
    }
}

/// How far a line of his own has got with the others.
enum ChatTick: Equatable {
    case none
    case sent
    case some(Int, Int)
    case delivered
    case read
}

/// The state of a complaint, the four the web app keeps: open, settled, refused, closed.
enum ComplaintState: String {
    case open
    case done
    case rejected
    case closed

    var label: String {
        switch self {
        case .open: return "مفتوحة"
        case .done: return "اتحلت"
        case .rejected: return "اترفضت"
        case .closed: return "مقفولة"
        }
    }

    var isOpen: Bool { self == .open }
}

/// A complaint as the log reads it out of the chat line it was filed with.
struct Complaint {
    let messageID: Double
    let ref: String
    let officer: String
    let what: String
    let mealRef: String
    let note: String
    let sent: String
    let kind: String
    let body: String
}

/// What the manager decided about one complaint, kept on the document under `cmp` keyed by the
/// complaint's reference — the same place and the same shape the web app keeps it in.
struct ComplaintDecision {
    let state: ComplaintState
    let note: String
    let by: String
    let closedAt: Double
}

/// The chat and the complaint log: which lines are complaints, what is still open, how many
/// arrived since the manager last looked, and how far his own lines have got. Pure, so the
/// badge, the ticks and the status can be tested without a network.
enum ChatEngine {

    /// The newest message id he has already seen, kept on the device.
    static let seenKey = "sufra.chat.lastSeen"

    /// الوقت اللي اتقال فيه، بالعربي وبالتوقيت المحلي: «الاثنين ١٤ ديسمبر · ١:٥٢ ص».
    /// الشات بيوصل بـISO فيه كسور ثانية، واللي بيتكتب على الشاشة لازم يبقى زي باقي التطبيق.
    static func sentLabel(_ iso: String) -> String {
        let frac = ISO8601DateFormatter()
        frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        guard let date = frac.date(from: iso) ?? plain.date(from: iso) else {
            // a shape this cannot read never prints itself: the day on its own when the text is one,
            // and «من غير وقت» when it is not. A machine stamp is not a time he can read.
            if let day = DayText.date(iso) { return HomeEngine.dayLabel(DayText.day(day)) }
            return "من غير وقت"
        }
        let day = DayText.day(date)
        let time = timeFormatter.string(from: date)
        return HomeEngine.dayLabel(day) + " · " + time
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_EG")
        f.dateFormat = "h:mm a"
        return f
    }()

    static func isComplaint(_ message: ChatMessage) -> Bool {
        message.kind == "complaint" || message.kind == "اعتراض"
    }

    static func visible(_ messages: [ChatMessage]) -> [ChatMessage] {
        messages.filter { !$0.deleted }.sorted { $0.id < $1.id }
    }

    /// How many arrived since he last opened the chat, not counting his own.
    static func unreadCount(_ messages: [ChatMessage], lastSeen: Double, me: String) -> Int {
        messages.filter { $0.id > lastSeen && $0.userID != me && !$0.deleted }.count
    }

    // MARK: - mentions

    static func mentionsMe(_ message: ChatMessage, me: String) -> Bool {
        !me.isEmpty && message.mentions.contains(me)
    }

    /// Lines that name him since he last looked, which is what the @ badge counts.
    static func mentionCount(_ messages: [ChatMessage], lastSeen: Double, me: String) -> Int {
        messages.filter { $0.id > lastSeen && !$0.deleted && mentionsMe($0, me: me) }.count
    }

    /// The line that answers him specifically: a reply to one of his own.
    static func repliesToMe(_ message: ChatMessage, in messages: [ChatMessage], me: String) -> Bool {
        guard let replyTo = message.replyTo, !me.isEmpty else { return false }
        return messages.contains { $0.id == replyTo && $0.userID == me }
    }

    // MARK: - receipts

    /// How far one of his lines has got with everyone else in the room.
    static func tick(_ id: Double, receipts: [ChatReceipt], me: String) -> ChatTick {
        let others = receipts.filter { $0.userID != me }
        guard !others.isEmpty else { return .none }
        let n = others.count
        let seen = others.filter { $0.rid >= id }.count
        let got = others.filter { $0.did >= id }.count
        if seen == n { return .read }
        if got == n { return .delivered }
        if got > 0 { return .some(got, n) }
        return .sent
    }

    /// Who has seen one of his lines, by name: read it, had it delivered but not read it, or
    /// not had it at all. This is the breakdown the web app shows when a tick is tapped, and on
    /// a disputed charge it is the thing that settles the argument.
    static func receiptBreakdown(_ id: Double, receipts: [ChatReceipt], me: String)
        -> (seen: [String], delivered: [String], notDelivered: [String]) {
        let others = receipts.filter { $0.userID != me }
        func name(_ r: ChatReceipt) -> String { r.displayName.isEmpty ? r.userID : r.displayName }
        return (others.filter { $0.rid >= id }.map(name),
                others.filter { $0.rid < id && $0.did >= id }.map(name),
                others.filter { $0.did < id }.map(name))
    }

    static func tickText(_ tick: ChatTick) -> String {
        switch tick {
        case .none: return ""
        case .sent: return "✓"
        case .some(let d, let n): return "✓ \(d)/\(n)"
        case .delivered, .read: return "✓✓"
        }
    }

    // MARK: - typing

    /// Who is writing right now, in one line. Empty when nobody is.
    static func typingLine(_ names: [String]) -> String {
        let clean = names.filter { !$0.isEmpty }
        if clean.isEmpty { return "" }
        if clean.count == 1 { return clean[0] + " بيكتب…" }
        return clean.joined(separator: "، ") + " بيكتبوا…"
    }

    // MARK: - complaints

    static func complaints(_ messages: [ChatMessage]) -> [ChatMessage] {
        visible(messages).filter(isComplaint).reversed()
    }

    /// A complaint is open until a later line answers it. The answer is the decision, written
    /// in the chat so the officer sees it there and not only in the log.
    static func isAnswered(_ complaint: ChatMessage, in messages: [ChatMessage]) -> Bool {
        messages.contains { $0.id > complaint.id && !$0.deleted && $0.replyTo == complaint.id }
    }

    static func openCount(_ messages: [ChatMessage]) -> Int {
        complaints(messages).filter { !isAnswered($0, in: messages) }.count
    }

    /// The reference the complaint was filed under. The web app writes it into the line as
    /// القرار في الشكوى بيتكتب من مسؤول الكتيبة (صاحبها أو نائبه)، مش من أي عضو. الشاشة كانت
    /// بتعرض أزرار القرار لكل الناس، فأي ضابط كان يقدر يقفل شكوى زميله.
    static func canDecide(role: String) -> Bool {
        role == "owner" || role == "deputy"
    }

    /// «مرجع الشكوى: X»; a line without one is known by its message id, the way the web names it.
    static func complaintRef(_ message: ChatMessage) -> String {
        if let ref = value(after: "مرجع الشكوى:", in: message.body) { return ref }
        return "M" + String(Int(message.id))
    }

    private static func value(after label: String, in body: String) -> String? {
        guard let range = body.range(of: label) else { return nil }
        let rest = body[range.upperBound...]
        let token = rest.drop { $0 == " " || $0 == "\t" }
        let end = token.firstIndex { $0 == " " || $0 == "\n" || $0 == "\r" } ?? token.endIndex
        var out = String(token[..<end]).trimmingCharacters(in: .whitespaces)
        while let last = out.last, last == "." || last == "،" || last == ":" {
            out.removeLast()
        }
        return out.isEmpty ? nil : out
    }

    /// The words between a label and the next of a few boundaries, for the parts of a complaint
    /// that are a phrase rather than a single token.
    private static func phrase(after label: String, until stops: [String], in body: String) -> String? {
        guard let range = body.range(of: label) else { return nil }
        var rest = String(body[range.upperBound...])
        for stop in stops {
            if let cut = rest.range(of: stop) { rest = String(rest[..<cut.lowerBound]) }
        }
        let out = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        return out.isEmpty ? nil : out
    }

    static func parsed(_ message: ChatMessage) -> Complaint {
        let what = phrase(after: "في حاجة غلط في", until: [" يوم ", "\n"], in: message.body) ?? ""
        let officer = phrase(after: "أنا", until: [".", "\n"], in: message.body) ?? message.senderName
        return Complaint(messageID: message.id,
                         ref: complaintRef(message),
                         officer: officer,
                         what: what,
                         mealRef: value(after: "مرجع الوجبة:", in: message.body) ?? "",
                         note: note(from: message.body),
                         sent: message.createdAt,
                         kind: what.hasPrefix("وجبة") ? "شكوى على وجبة" : "اعتراض على الحساب",
                         body: message.body)
    }

    /// What the officer wrote in his own words: everything after «كلامي:». The note starts on
    /// the line below the label, so the newline has to go with the rest of the surrounding
    /// space — trimming only spaces left it in front of his words.
    static func note(from body: String) -> String {
        guard let range = body.range(of: "كلامي:") else {
            return body.split(separator: "\n").dropFirst()
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("مرجع ") }
                .joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return String(body[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The decisions the manager has recorded, read from the document.
    static func decisions(_ raw: [String: Any]) -> [String: ComplaintDecision] {
        guard let cmp = raw["cmp"] as? [String: Any] else { return [:] }
        var out: [String: ComplaintDecision] = [:]
        for (ref, value) in cmp {
            guard let row = value as? [String: Any] else { continue }
            let st = ComplaintState(rawValue: (row["st"] as? String) ?? "open") ?? .open
            out[ref] = ComplaintDecision(state: st,
                                         note: (row["note"] as? String) ?? "",
                                         by: (row["by"] as? String) ?? "",
                                         closedAt: number(row["closedAt"]))
        }
        return out
    }

    private static func number(_ value: Any?) -> Double {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let n = value as? NSNumber { return n.doubleValue }
        return 0
    }

    static func state(_ decisions: [String: ComplaintDecision], ref: String) -> ComplaintState {
        decisions[ref]?.state ?? .open
    }

    /// The line the decision is written into the chat as, so the officer reads it where he
    /// filed it. This is the web app's own wording.
    static func decisionLine(_ state: ComplaintState, note: String) -> String {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return "الشكوى " + state.label + (trimmed.isEmpty ? "" : " — " + trimmed)
    }
}
