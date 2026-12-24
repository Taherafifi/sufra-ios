import Foundation

extension AppModel {

    /// One line by id, for a reply whose parent is older than the window the chat loads: the web
    /// app fetches it the same way when a quoted line is tapped.
    func chatMessage(id: Double) async -> ChatMessage? {
        guard let s = session else { return nil }
        if s.access == "demo" {
            return ((try? JSONDecoder().decode([ChatMessage].self, from: Data(DemoData.shifted(Self.demoChat).utf8))) ?? [])
                .first { $0.id == id }
        }
        guard let data = try? await sendChat(
            path: "/rest/v1/messages?select=id,user_id,sender_name,body,created_at,deleted_at,kind,reply_to,mentions&id=eq.\(Int(id))",
            method: "GET",
            body: nil,
            token: s.access
        ) else { return nil }
        return (try? JSONDecoder().decode([ChatMessage].self, from: data))?.first
    }

    /// The battalion chat, read from the same `messages` table the web app uses.
    /// ١٢٧ — هل السيرفر رد أصلاً؟ `chatMessages()` بترجع `[]` في الحالتين (شات فاضي أو طلب فشل)،
    /// وفحص الجهاز كان بيقرا الفاضي على إنه «مفيش رد من السيرفر». النوع ده بيفرّق بينهم.
    enum ChatFetch {
        case answered([ChatMessage])
        case failed
    }

    func chatFetch() async -> ChatFetch {
        guard let s = session else { return .failed }
        if s.access == "demo" {
            let list = (try? JSONDecoder().decode([ChatMessage].self, from: Data(DemoData.shifted(Self.demoChat).utf8))) ?? []
            return .answered(list)
        }
        do {
            let data = try await sendChat(
                path: "/rest/v1/messages?select=id,user_id,sender_name,body,created_at,deleted_at,kind,reply_to,mentions&order=id.desc&limit=150",
                method: "GET",
                body: nil,
                token: s.access
            )
            guard let list = try? JSONDecoder().decode([ChatMessage].self, from: data) else { return .failed }
            return .answered(list)
        } catch {
            return .failed
        }
    }

    func chatMessages() async -> [ChatMessage] {
        if case .answered(let list) = await chatFetch() { return list }
        return []
    }

    /// السطور اللي نزلت بعد آخر رقم عندنا: قراءة صغيرة على الـid، مش نافذة الشات كلها.
    ///
    /// الشات كان بيقرا مرة واحدة وخلاص، فرسالة جديدة مش بتظهر غير لما يتقفل ويتفتح (١٧٥).
    func chatMessages(after id: Double) async -> [ChatMessage] {
        guard let s = session else { return [] }
        if s.access == "demo" { return [] }
        guard let data = try? await sendChat(
            path: "/rest/v1/messages?select=id,user_id,sender_name,body,created_at,deleted_at,kind,reply_to,mentions&id=gt.\(Int(id))&order=id.asc&limit=100",
            method: "GET",
            body: nil,
            token: s.access
        ) else { return [] }
        return (try? JSONDecoder().decode([ChatMessage].self, from: data)) ?? []
    }

    /// Sending is the web app's own RPC, so a message from the phone is the same message the
    /// web app would have written.
    func chatSend(_ text: String, complaint: Bool = false,
                  mentions: [String] = [], replyTo: Double? = nil) async -> Bool {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty, let s = session else { return false }
        error = nil
        if s.access == "demo" { return true }
        guard Config.mayWrite(battalionID: battalionID) else {
            error = Config.readOnlyNote
            return false
        }
        var payload: [String: Any] = ["p_body": body, "p_mentions": mentions]
        if complaint { payload["p_kind"] = "complaint" }
        if let replyTo { payload["p_reply_to"] = replyTo }
        do {
            _ = try await sendChat(path: "/rest/v1/rpc/send_message", method: "POST",
                                   body: payload, token: s.access)
            return true
        } catch {
            self.error = (error as? ApiError)?.message ?? "الرسالة ما اتبعتتش. جرّب تاني."
            return false
        }
    }

    func chatMarkRead() async {
        guard let s = session, s.access != "demo" else { return }
        _ = try? await sendChat(path: "/rest/v1/rpc/mark_read", method: "POST", body: [:], token: s.access)
    }

    /// A tiny request path for the chat, next to the document path, with the same headers.
    private func sendChat(path: String, method: String, body: [String: Any]?, token: String) async throws -> Data {
        guard let url = URL(string: SupabaseTarget.current.url.absoluteString + path) else {
            throw ApiError(message: "عنوان السيرفر غلط.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(SupabaseTarget.current.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 25
        if let body { req.httpBody = try? JSONSerialization.data(withJSONObject: body) }
        let (data, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code >= 400 {
            // The same verdict every other request gets. A dead session is not a chat outage, and
            // the sentence it lands on must not be this screen's.
            let text = String(data: data, encoding: .utf8) ?? ""
            let ended = applySessionVerdict(code, text, path: path)
            throw ApiError(message: ended ? SessionNote.ended : "الشات مش متاح دلوقتي.",
                           status: code, serverText: text)
        }
        return data
    }


    /// How many messages arrived since he last opened the chat, for the badge on the header
    /// button. Cheap enough to run when a screen appears.
    func chatUnreadCount() async -> Int {
        let messages = await chatMessages()
        let lastSeen = UserDefaults.standard.double(forKey: ChatEngine.seenKey)
        return ChatEngine.unreadCount(messages, lastSeen: lastSeen, me: session?.uid ?? "")
    }

    /// The sample chat demo mode shows, so the screen can be looked at with no account.
    static let demoChat = """
    [{"id":1,"user_id":"o1","sender_name":"محمود","body":"يا ريّس، نصيبي في الغدا محسوب مرتين؟","created_at":"2026-12-15T18:00:00Z","deleted_at":null,"kind":"complaint","reply_to":null},
     {"id":2,"user_id":"m1","sender_name":"مسؤول الميس","body":"شيكت، محسوب مرة واحدة. هبعتلك الكشف.","created_at":"2026-12-15T18:05:00Z","deleted_at":null,"kind":"","reply_to":1},
     {"id":3,"user_id":"o2","sender_name":"سيد","body":"الأنبوبة الجديدة وصلت؟","created_at":"2026-12-15T19:00:00Z","deleted_at":null,"kind":"","reply_to":null}]
    """

    /// How far his own lines have got: one row per member with the newest line they read and
    /// the newest that reached them.
    func chatReceipts() async -> [ChatReceipt] {
        guard let s = session, s.access != "demo" else { return [] }
        guard let data = try? await sendChat(path: "/rest/v1/rpc/chat_receipts", method: "POST",
                                             body: [:], token: s.access) else { return [] }
        return (try? JSONDecoder().decode([ChatReceipt].self, from: data)) ?? []
    }

    /// The room's members, so the manager can see who is in it and mute an officer.
    func chatMembers() async -> [ChatMember] {
        guard let s = session, s.access != "demo" else { return [] }
        guard let data = try? await sendChat(
            path: "/rest/v1/members?select=user_id,display_name,role,muted,status",
            method: "GET", body: nil, token: s.access) else { return [] }
        return (try? JSONDecoder().decode([ChatMember].self, from: data)) ?? []
    }

    /// Who is writing right now. The server expires an entry a few seconds after it is set.
    func chatTypingNow() async -> [String] {
        guard let s = session, s.access != "demo" else { return [] }
        guard let data = try? await sendChat(path: "/rest/v1/rpc/chat_typing_now", method: "POST",
                                             body: [:], token: s.access) else { return [] }
        struct Row: Decodable {
            let name: String
            private enum K: String, CodingKey { case name }
            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: K.self)
                name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
            }
        }
        let rows = (try? JSONDecoder().decode([Row].self, from: data)) ?? []
        return rows.map { $0.name }.filter { !$0.isEmpty }
    }

    /// Says he is writing, at most as often as the server needs. Never allowed to fail loudly.
    func chatSetTyping() async {
        guard let s = session, s.access != "demo" else { return }
        guard Config.mayWrite(battalionID: battalionID) else { return }
        _ = try? await sendChat(path: "/rest/v1/rpc/chat_set_typing", method: "POST",
                                body: [:], token: s.access)
    }

    /// Mutes an officer or lets him speak again. The manager's own action, so it needs the write
    /// guard like every other change.
    func chatSetMuted(_ userID: String, _ muted: Bool) async -> Bool {
        guard let s = session, !userID.isEmpty else { return false }
        error = nil
        if s.access == "demo" { return true }
        guard Config.mayWrite(battalionID: battalionID) else {
            error = Config.readOnlyNote
            return false
        }
        do {
            _ = try await sendChat(path: "/rest/v1/rpc/set_muted", method: "POST",
                                   body: ["p_user": userID, "p_muted": muted], token: s.access)
            return true
        } catch {
            self.error = (error as? ApiError)?.message ?? "مش عارف أغيّر الكتم دلوقتي."
            return false
        }
    }

    /// How many lines name him since he last looked, for the @ badge.
    func chatMentionsCount() async -> Int {
        guard let s = session, s.access != "demo" else { return 0 }
        guard let data = try? await sendChat(path: "/rest/v1/rpc/mentions_count", method: "POST",
                                             body: [:], token: s.access) else { return 0 }
        if let n = try? JSONDecoder().decode(Int.self, from: data) { return n }
        return 0
    }

    /// The decisions recorded on the document, keyed by complaint reference.
    var complaintDecisions: [String: ComplaintDecision] { ChatEngine.decisions(rawDoc) }

    /// Records a decision and writes it into the chat as a reply to the complaint, so the
    /// officer reads it where he filed it. Both halves are the web app's own behaviour.
    func setComplaintState(ref: String, state: ComplaintState, note: String, replyTo: Double) async -> Bool {
        guard !ref.isEmpty else { return false }
        let now = Date().timeIntervalSince1970 * 1000
        let ok = await writeDoc("شكوى \(ref): \(state.label)" + (note.isEmpty ? "" : " — \(note)")) { doc in
            var cmp = doc["cmp"] as? [String: Any] ?? [:]
            var row = cmp[ref] as? [String: Any] ?? [:]
            row["st"] = state.rawValue
            row["note"] = note
            row["by"] = self.member?.displayName ?? ""
            row["at"] = now
            row["closedAt"] = state.isOpen ? 0 : now
            cmp[ref] = row
            doc["cmp"] = cmp
        }
        if ok {
            let sent = await chatSend(ChatEngine.decisionLine(state, note: note),
                                      replyTo: replyTo > 0 ? replyTo : nil)
            if !sent {
                // القرار اتسجل على المستند، والرد ما وصلش للشات: الضابط مش هيشوف القرار مكان ما شكا
                self.error = "القرار اتسجل، بس الرد ما اتبعتش في الشات. ابعت الرد تاني عشان الضابط يشوف القرار مكان شكوته."
            }
        }
        return ok
    }
}
