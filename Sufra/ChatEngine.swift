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

    private enum K: String, CodingKey {
        case id, user_id, sender_name, body, created_at, deleted_at, kind, reply_to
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
    }
}

/// The chat and the complaint log: which lines are complaints, what is still open, and how
/// many arrived since the manager last looked. Pure, so the badge and the status can be
/// tested without a network.
enum ChatEngine {

    /// The newest message id he has already seen, kept on the device.
    static let seenKey = "sufra.chat.lastSeen"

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
}
