import XCTest
@testable import Sufra

/// الرد والوجبة في الشات: the quoted line above a reply, the preview above the composer, the meal
/// id a line names turned into a chip, and the complaint line the phone files. The web app writes
/// and reads the same shapes, so a complaint filed here has to read the same there.
final class ChatReplyTests: XCTestCase {

    private func message(_ body: String, deleted: Bool = false) throws -> ChatMessage {
        let raw: [String: Any] = [
            "id": 7,
            "user_id": "u1",
            "sender_name": "محمود",
            "body": body,
            "created_at": "2026-12-15T18:00:00Z",
            "deleted_at": deleted ? "2026-12-15T18:05:00Z" : NSNull(),
            "kind": "complaint",
            "reply_to": NSNull(),
            "mentions": []
        ]
        let data = try JSONSerialization.data(withJSONObject: raw)
        return try JSONDecoder().decode(ChatMessage.self, from: data)
    }

    // MARK: - the meal a line names

    func testALineWithNoMealIsOneRunOfText() {
        let body = "يا ريّس، نصيبي في الغدا محسوب مرتين؟"
        XCTAssertEqual(ChatEngine.segments(body), [.text(body)])
    }

    /// The label stays with the words so the line reads as he wrote it, and the id comes out on its
    /// own so it can be a chip.
    func testAMealIdComesOutOfTheLineAndTheLabelStays() {
        let body = "مرجع الوجبة: m1\nكلامي: نصيبي محسوب مرتين"
        XCTAssertEqual(ChatEngine.segments(body),
                       [.text("مرجع الوجبة: "), .meal("m1"), .text("\nكلامي: نصيبي محسوب مرتين")])
    }

    func testALineThatIsOnlyAMealReference() {
        XCTAssertEqual(ChatEngine.segments("مرجع الوجبة: m1"),
                       [.text("مرجع الوجبة: "), .meal("m1")])
    }

    func testTwoMealsInOneLineBothComeOut() {
        let segments = ChatEngine.segments("أ: مرجع الوجبة: m1 وب: مرجع الوجبة: m2.")
        XCTAssertEqual(segments.filter { if case .meal = $0 { return true } else { return false } },
                       [.meal("m1"), .meal("m2")])
    }

    func testAnIdWithOtherCharactersIsNotAMealReference() {
        let body = "مرجع الوجبة: غير معروف"
        XCTAssertEqual(ChatEngine.segments(body), [.text(body)])
    }

    // MARK: - the reply preview and the quoted line

    func testThePreviewIsTheFirstEightyCharactersOnOneLine() {
        XCTAssertEqual(ChatEngine.replyPreview("قصير"), "قصير")
        let long = String(repeating: "ا", count: 120)
        XCTAssertEqual(ChatEngine.replyPreview(long).count, 80)
        XCTAssertEqual(ChatEngine.replyPreview("سطر\nتانى"), "سطر تانى")
    }

    func testTheQuotedLineIsTheFirstSeventyCharacters() {
        let long = String(repeating: "ب", count: 120)
        XCTAssertEqual(ChatEngine.quotedText(try? message(long)).count, 70)
    }

    /// A deleted line says so, and a line the chat never loaded is named as not loaded rather than
    /// passed off as the message itself.
    func testADeletedOrUnloadedParentSaysWhatItIs() {
        XCTAssertEqual(ChatEngine.quotedText(try? message("اتمسحت", deleted: true)), "اتحذفت")
        XCTAssertEqual(ChatEngine.quotedText(nil), "الرسالة الأصلية مش محمّلة")
    }

    // MARK: - filing a complaint

    /// The line the phone files reads back through the app's own parser: the reference, the meal,
    /// the line he complained about, who he is and what he wrote.
    func testAComplaintFiledOnThePhoneReadsBackTheSame() throws {
        let body = ChatEngine.complaintBody(name: "محمود",
                                            what: "وجبة غدا الضباط",
                                            date: "2026-12-15",
                                            mealID: "m1",
                                            ref: "WC-AB12CD",
                                            note: "نصيبي محسوب مرتين")
        let parsed = ChatEngine.parsed(try message(body))
        XCTAssertEqual(parsed.ref, "WC-AB12CD")
        XCTAssertEqual(parsed.mealRef, "m1")
        XCTAssertEqual(parsed.what, "وجبة غدا الضباط")
        XCTAssertEqual(parsed.officer, "محمود")
        XCTAssertEqual(parsed.note, "نصيبي محسوب مرتين")
        XCTAssertEqual(parsed.kind, "شكوى على وجبة")
    }

    func testAComplaintAboutTheAccountCarriesNoMeal() throws {
        let body = ChatEngine.complaintBody(name: "سيد",
                                            what: "الحساب",
                                            date: "2026-12-15",
                                            mealID: "",
                                            ref: "WC-99",
                                            note: "الرصيد مش زي اللي في الورقة")
        let parsed = ChatEngine.parsed(try message(body))
        XCTAssertEqual(parsed.mealRef, "")
        XCTAssertEqual(parsed.what, "الحساب")
        XCTAssertEqual(parsed.officer, "سيد")
        XCTAssertEqual(parsed.kind, "اعتراض على الحساب")
        XCTAssertFalse(body.contains("مرجع الوجبة:"))
    }

    func testTheReferenceIsTheSameForTheSameSeed() {
        let ref = ChatEngine.newComplaintRef("1766000000000")
        XCTAssertTrue(ref.hasPrefix("WC-"))
        XCTAssertEqual(ref.count, 9)
        XCTAssertEqual(ref, ChatEngine.newComplaintRef("1766000000000"))
        XCTAssertEqual(ref, ref.uppercased())
    }
}
