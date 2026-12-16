import XCTest
@testable import Sufra

/// الشات وسجل الشكاوى: the four things the room carries — an @ that counts, ticks, a typing
/// line, and the manager's mute — and the complaint log's four states with its reply.
final class ChatFeatureTests: XCTestCase {

    private func message(_ id: Double, from: String, body: String = "تمام",
                         kind: String = "", replyTo: Double? = nil,
                         mentions: [String] = []) throws -> ChatMessage {
        var json: [String: Any] = ["id": id, "user_id": from, "sender_name": from,
                                   "body": body, "created_at": "2026-12-15T18:00:00Z",
                                   "kind": kind, "mentions": mentions]
        if let replyTo { json["reply_to"] = replyTo }
        let data = try JSONSerialization.data(withJSONObject: json)
        return try JSONDecoder().decode(ChatMessage.self, from: data)
    }

    private func receipt(_ id: String, rid: Double, did: Double, role: String = "officer") throws -> ChatReceipt {
        let json: [String: Any] = ["user_id": id, "display_name": id, "role": role,
                                   "rid": rid, "did": did]
        let data = try JSONSerialization.data(withJSONObject: json)
        return try JSONDecoder().decode(ChatReceipt.self, from: data)
    }

    // MARK: mentions

    func testAMentionCountsOnHisBadgeUntilHeLooks() throws {
        let messages = [try message(1, from: "a", mentions: ["me"]),
                        try message(2, from: "b"),
                        try message(3, from: "c", mentions: ["someone-else"])]
        XCTAssertTrue(ChatEngine.mentionsMe(messages[0], me: "me"))
        XCTAssertFalse(ChatEngine.mentionsMe(messages[1], me: "me"))
        XCTAssertEqual(ChatEngine.mentionCount(messages, lastSeen: 0, me: "me"), 1)
        XCTAssertEqual(ChatEngine.mentionCount(messages, lastSeen: 1, me: "me"), 0)
        XCTAssertEqual(ChatEngine.mentionCount(messages, lastSeen: 0, me: ""), 0,
                       "an empty id names nobody")
    }

    func testAReplyToHisOwnLineIsMarked() throws {
        let messages = [try message(1, from: "me"), try message(2, from: "a", replyTo: 1)]
        XCTAssertTrue(ChatEngine.repliesToMe(messages[1], in: messages, me: "me"))
        XCTAssertFalse(ChatEngine.repliesToMe(messages[0], in: messages, me: "me"))
    }

    // MARK: ticks

    func testTicksFollowTheFurthestReader() throws {
        let two = [try receipt("a", rid: 0, did: 0), try receipt("b", rid: 0, did: 0)]
        XCTAssertEqual(ChatEngine.tick(5, receipts: two, me: "me"), .sent)

        let oneDelivered = [try receipt("a", rid: 0, did: 5), try receipt("b", rid: 0, did: 0)]
        XCTAssertEqual(ChatEngine.tick(5, receipts: oneDelivered, me: "me"), .some(1, 2))

        let allDelivered = [try receipt("a", rid: 0, did: 5), try receipt("b", rid: 0, did: 6)]
        XCTAssertEqual(ChatEngine.tick(5, receipts: allDelivered, me: "me"), .delivered)

        let allRead = [try receipt("a", rid: 5, did: 5), try receipt("b", rid: 9, did: 9)]
        XCTAssertEqual(ChatEngine.tick(5, receipts: allRead, me: "me"), .read)

        XCTAssertEqual(ChatEngine.tick(5, receipts: [], me: "me"), .none,
                       "a room with nobody else in it has nobody to read a line")
    }

    func testTickTextIsTheWebAppsOwn() {
        XCTAssertEqual(ChatEngine.tickText(.none), "")
        XCTAssertEqual(ChatEngine.tickText(.sent), "✓")
        XCTAssertEqual(ChatEngine.tickText(.some(1, 3)), "✓ 1/3")
        XCTAssertEqual(ChatEngine.tickText(.delivered), "✓✓")
        XCTAssertEqual(ChatEngine.tickText(.read), "✓✓")
    }

    // MARK: typing

    func testTheTypingLineNamesWhoIsWriting() {
        XCTAssertEqual(ChatEngine.typingLine([]), "")
        XCTAssertEqual(ChatEngine.typingLine(["محمود"]), "محمود بيكتب…")
        XCTAssertEqual(ChatEngine.typingLine(["محمود", "سيد"]), "محمود، سيد بيكتبوا…")
    }

    // MARK: complaints

    func testAComplaintIsReadOutOfItsLine() throws {
        let body = """
        أنا محمود. في حاجة غلط في وجبة غدا الضباط يوم 15/12/2026 الساعة 6:30 م
        مرجع الوجبة: m1
        مرجع الشكوى: CMP-77
        كلامي:
        نصيبي محسوب مرتين
        """
        let complaint = ChatEngine.parsed(try message(9, from: "o1", body: body, kind: "complaint"))
        XCTAssertEqual(complaint.ref, "CMP-77")
        XCTAssertEqual(complaint.officer, "محمود")
        XCTAssertEqual(complaint.mealRef, "m1")
        XCTAssertEqual(complaint.note, "نصيبي محسوب مرتين")
        XCTAssertEqual(complaint.kind, "شكوى على وجبة")
    }

    func testAComplaintWithoutAReferenceIsKnownByItsMessageId() throws {
        let complaint = ChatEngine.parsed(try message(42, from: "o1", body: "في حاجة غلط", kind: "complaint"))
        XCTAssertEqual(complaint.ref, "M42")
    }

    func testTheFourStatesAndTheDecisionsBehindThem() throws {
        let raw: [String: Any] = ["cmp": [
            "CMP-1": ["st": "done", "note": "اتحسبت مرة واحدة", "by": "مسؤول الميس", "closedAt": 1_700_000_000_000],
            "CMP-2": ["st": "rejected", "note": "الحساب صح", "by": "مسؤول الميس", "closedAt": 1_700_000_000_000],
            "CMP-3": ["st": "closed", "note": "", "by": "مسؤول الميس", "closedAt": 1_700_000_000_000]
        ]]
        let decisions = ChatEngine.decisions(raw)
        XCTAssertEqual(ChatEngine.state(decisions, ref: "CMP-1"), .done)
        XCTAssertEqual(ChatEngine.state(decisions, ref: "CMP-2"), .rejected)
        XCTAssertEqual(ChatEngine.state(decisions, ref: "CMP-3"), .closed)
        XCTAssertEqual(ChatEngine.state(decisions, ref: "CMP-4"), .open, "a complaint with no decision is open")
        XCTAssertEqual(decisions["CMP-1"]?.note, "اتحسبت مرة واحدة")
        XCTAssertFalse(ChatEngine.state(decisions, ref: "CMP-1").isOpen)
        XCTAssertTrue(ChatEngine.state(decisions, ref: "CMP-4").isOpen)
    }

    func testTheFourStateLabels() {
        XCTAssertEqual(ComplaintState.open.label, "مفتوحة")
        XCTAssertEqual(ComplaintState.done.label, "اتحلت")
        XCTAssertEqual(ComplaintState.rejected.label, "اترفضت")
        XCTAssertEqual(ComplaintState.closed.label, "مقفولة")
    }

    /// The decision is written into the chat as a reply to the complaint, which is the round
    /// trip the officer sees.
    func testTheDecisionLineIsTheReply() {
        XCTAssertEqual(ChatEngine.decisionLine(.done, note: "اتحسبت مرة واحدة"),
                       "الشكوى اتحلت — اتحسبت مرة واحدة")
        XCTAssertEqual(ChatEngine.decisionLine(.closed, note: "  "), "الشكوى مقفولة")
    }

    func testAnAnsweredComplaintIsNoLongerOpen() throws {
        let complaint = try message(1, from: "o1", kind: "complaint")
        let answer = try message(2, from: "m1", body: "اتحلت", replyTo: 1)
        XCTAssertTrue(ChatEngine.isAnswered(complaint, in: [complaint, answer]))
        XCTAssertEqual(ChatEngine.openCount([complaint, answer]), 0)
        XCTAssertEqual(ChatEngine.openCount([complaint]), 1)
    }
    /// شوف مين شاف: the tick's breakdown names who read it, who only had it delivered, and who
    /// has not had it.
    func testTheSeenBreakdownNamesEveryone() throws {
        let receipts = [try receipt("a", rid: 5, did: 6),
                        try receipt("b", rid: 0, did: 6),
                        try receipt("c", rid: 0, did: 0)]
        let breakdown = ChatEngine.receiptBreakdown(5, receipts: receipts, me: "me")
        XCTAssertEqual(breakdown.seen, ["a"])
        XCTAssertEqual(breakdown.delivered, ["b"])
        XCTAssertEqual(breakdown.notDelivered, ["c"])
    }

}
