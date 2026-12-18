import XCTest
@testable import Sufra

/// الشات وسجل الشكاوى: the badge count, which lines are complaints, and which are answered.
final class ChatTests: XCTestCase {

    private func messages(_ json: String) throws -> [ChatMessage] {
        try JSONDecoder().decode([ChatMessage].self, from: Data(json.utf8))
    }

    private let sample = """
    [{"id":1,"user_id":"o1","sender_name":"محمود","body":"نصيبي غلط","created_at":"2026-12-15T18:00:00Z","deleted_at":null,"kind":"complaint","reply_to":null},
     {"id":2,"user_id":"m1","sender_name":"مسؤول الميس","body":"شيكت","created_at":"2026-12-15T18:05:00Z","deleted_at":null,"kind":"","reply_to":1},
     {"id":3,"user_id":"o2","sender_name":"سيد","body":"الأنبوبة وصلت؟","created_at":"2026-12-15T19:00:00Z","deleted_at":null,"kind":"","reply_to":null},
     {"id":4,"user_id":"o3","sender_name":"كريم","body":"اتمسحت","created_at":"2026-12-15T19:10:00Z","deleted_at":"2026-12-15T19:20:00Z","kind":"","reply_to":null}]
    """

    /// بند ٢٤١ (الجزء الأول): أزرار قرار الشكوى للمسؤول بس.
    /// السيناريو: ضابط عادي فتح «سجل الشكاوى» ولقى أزرار «اتحلت / اترفضت / مقفولة» تحت كل شكوى،
    /// وكان يقدر يقفل شكوى زميله. المطلوب: القرار لصاحب الكتيبة أو نائبه بس، والضابط بيقرا القرار.
    func testOnlyAManagerDecidesAComplaint() {
        XCTAssertTrue(ChatEngine.canDecide(role: "owner"))
        XCTAssertTrue(ChatEngine.canDecide(role: "deputy"))
        XCTAssertFalse(ChatEngine.canDecide(role: "officer"))
        XCTAssertFalse(ChatEngine.canDecide(role: ""), "an unknown role decides nothing")
    }

    func testOnlyUndeliveredOtherPeoplesLinesCount() throws {
        let all = try messages(sample)
        // he has seen up to 1, and his own lines never count against him
        XCTAssertEqual(ChatEngine.unreadCount(all, lastSeen: 1, me: "m1"), 1)
        XCTAssertEqual(ChatEngine.unreadCount(all, lastSeen: 3, me: "m1"), 0)
        // four lines in the fixture: one of his own, one deleted, so two can be unread
        XCTAssertEqual(ChatEngine.unreadCount(all, lastSeen: 0, me: "m1"), 2)
        // a deleted line never shows up as unread
        XCTAssertEqual(ChatEngine.unreadCount(all, lastSeen: 3, me: "o2"), 0)
    }

    func testDeletedLinesAreNotShown() throws {
        let visible = ChatEngine.visible(try messages(sample))
        XCTAssertEqual(visible.map { $0.id }, [1, 2, 3])
    }

    func testTheComplaintLogKnowsWhatIsStillOpen() throws {
        let all = try messages(sample)
        let complaints = ChatEngine.complaints(all)
        XCTAssertEqual(complaints.count, 1)
        XCTAssertEqual(complaints[0].id, 1)
        XCTAssertTrue(ChatEngine.isAnswered(complaints[0], in: all), "the reply points back at it")
        XCTAssertEqual(ChatEngine.openCount(all), 0)
    }

    func testAComplaintWithNoAnswerIsOpen() throws {
        let all = try messages("""
        [{"id":5,"user_id":"o1","sender_name":"محمود","body":"اعتراض","created_at":"2026-12-15T20:00:00Z","deleted_at":null,"kind":"complaint","reply_to":null}]
        """)
        XCTAssertEqual(ChatEngine.openCount(all), 1)
        XCTAssertFalse(ChatEngine.isAnswered(all[0], in: all))
    }

    /// The sample chat demo mode shows has to parse, or the screen is empty in demo mode.
    @MainActor
    func testTheDemoChatParses() throws {
        let demo = try messages(AppModel.demoChat)
        XCTAssertEqual(demo.count, 3)
        XCTAssertEqual(ChatEngine.openCount(demo), 0)
        XCTAssertEqual(ChatEngine.unreadCount(demo, lastSeen: 0, me: "m1"), 2)
    }
}
