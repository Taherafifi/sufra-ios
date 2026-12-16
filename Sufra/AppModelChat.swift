import Foundation

extension AppModel {

    /// The battalion chat, read from the same `messages` table the web app uses.
    func chatMessages() async -> [ChatMessage] {
        guard let s = session else { return [] }
        if s.access == "demo" {
            return (try? JSONDecoder().decode([ChatMessage].self, from: Data(Self.demoChat.utf8))) ?? []
        }
        do {
            let data = try await sendChat(
                path: "/rest/v1/messages?select=id,user_id,sender_name,body,created_at,deleted_at,kind,reply_to&order=id.desc&limit=150",
                method: "GET",
                body: nil,
                token: s.access
            )
            return (try? JSONDecoder().decode([ChatMessage].self, from: data)) ?? []
        } catch {
            return []
        }
    }

    /// Sending is the web app's own RPC, so a message from the phone is the same message the
    /// web app would have written.
    func chatSend(_ text: String, complaint: Bool = false) async -> Bool {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty, let s = session else { return false }
        error = nil
        if s.access == "demo" { return true }
        guard Config.mayWrite(battalionID: battalionID) else {
            error = Config.readOnlyNote
            return false
        }
        var payload: [String: Any] = ["p_body": body]
        if complaint { payload["p_kind"] = "complaint" }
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
        guard let url = URL(string: Config.supabaseURL.absoluteString + path) else {
            throw ApiError(message: "عنوان السيرفر غلط.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(Config.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 25
        if let body { req.httpBody = try? JSONSerialization.data(withJSONObject: body) }
        let (data, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code >= 400 {
            throw ApiError(message: "الشات مش متاح دلوقتي.")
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
}
