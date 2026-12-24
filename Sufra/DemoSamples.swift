import Foundation

/// The screens that only exist on the server — the chat, and what a real battalion's invitations
/// look like. The demo shows them with static examples decoded from the same shape the server
/// sends, so the UI is the real one; nothing sends, nothing is saved, and every screen that shows
/// them says they are examples. There is no engine behind this and there is nothing to fake.
enum DemoChat {

    static let messages: [ChatMessage] = decode("""
    [{"id": 1, "user_id": "demo-u1", "sender_name": "محمود", "kind": "text",
      "body": "الغدا النهارده سمك، اللي مش جاي يقول قبل الضهر.", "created_at": "2026-12-15T09:00:00Z"},
     {"id": 2, "user_id": "demo-u2", "sender_name": "سيد", "kind": "text",
      "body": "أنا جاي، احسبني معاهم.", "created_at": "2026-12-15T09:04:00Z"},
     {"id": 3, "user_id": "demo-u3", "sender_name": "كريم", "kind": "text",
      "body": "فاتورة السمك اتسجلت في المشتريات، والغاز اتوزّع على الوجبة.", "created_at": "2026-12-15T09:12:00Z"}]
    """)

    private static func decode<T: Decodable>(_ json: String) -> [T] {
        // تواريخ الأمثلة بتتزح مع يوم الدفتر، عشان الشات التجريبي يبان في نفس اليوم
        (try? JSONDecoder().decode([T].self, from: Data(DemoData.shifted(json).utf8))) ?? []
    }
}
