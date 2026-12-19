import XCTest
@testable import Sufra

/// ١٧٥ — الشات مابيجيبش رسايل جديدة وهو مفتوح.
///
/// السيناريو (اتكتب قبل الكود): شات الكتيبة مفتوح على الشاشة، وواحد بيبعت رسالة. اللي بيكتب
/// وقراءة الرسايل بيتحدّثوا كل ٤ ثواني، لكن السطور نفسها مابتتنزّلش تاني — فالرسالة مش بتظهر
/// غير لما تقفل الشات وتفتحه من الأول. وده نفسه اللي اشتكى منه U-88.
final class P6ChatLiveTests: XCTestCase {

    private func line(_ id: Double, _ body: String = "كلام", deleted: Bool = false) -> ChatMessage {
        let stamp = deleted ? #""deleted_at":"2026-12-18T10:05:00Z","# : ""
        let json = #"{"id":\#(id),"user_id":"u1","sender_name":"ظابط","body":"\#(body)","created_at":"2026-12-18T10:00:00Z",\#(stamp)"kind":"text","reply_to":null,"mentions":[]}"#
        return try! JSONDecoder().decode(ChatMessage.self, from: Data(json.utf8))
    }

    func testALineThatArrivesWhileTheRoomIsOpenShowsUp() {
        let loaded = [line(1), line(2)]
        let incoming = [line(1), line(2), line(3, "وصلت دلوقتي")]
        let fresh = ChatLive.fresh(loaded, incoming)
        XCTAssertEqual(fresh.map { $0.id }, [3], "الجديد بس هو اللي بيتحسب")
        XCTAssertEqual(ChatLive.merge(loaded, incoming).count, 3, "وبيتلم على اللي عندنا")
    }

    func testTheSamePollTwiceDoesNotDoubleTheLine() {
        let loaded = [line(1)]
        let incoming = [line(1), line(2)]
        let once = ChatLive.merge(loaded, incoming)
        let twice = ChatLive.merge(once, incoming)
        XCTAssertEqual(twice.map { $0.id }, [1, 2], "سطر واحد لكل رقم، مهما نادينا")
        XCTAssertTrue(ChatLive.fresh(once, incoming).isEmpty)
    }

    func testALineDeletedElsewhereLeavesTheRoom() {
        let loaded = [line(1), line(2)]
        let incoming = [line(2, deleted: true)]
        let merged = ChatLive.merge(loaded, incoming)
        XCTAssertEqual(merged.count, 2, "السطر مكانه")
        XCTAssertEqual(ChatEngine.visible(merged).map { $0.id }, [1], "بس مش باين في الشات")
    }

    func testTheWindowStaysTheNewestLines() {
        let loaded = (1...150).map { line(Double($0)) }
        let merged = ChatLive.merge(loaded, [line(151)])
        XCTAssertEqual(merged.count, 150)
        XCTAssertEqual(merged.last?.id, 151, "الأحدث هو اللي يفضل")
        XCTAssertEqual(merged.first?.id, 2, "وأقدم سطر هو اللي يمشي")
    }

    func testAnEmptyRoomHasNoNewestLine() {
        XCTAssertEqual(ChatLive.newest([]), 0, "من غير سطور، القراءة الجديدة بتبدأ من الأول")
    }
}
