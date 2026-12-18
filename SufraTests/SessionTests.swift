import XCTest
@testable import Sufra

/// الجلسة: متى تتجدد، ومتى تخلص، وإنها بتتحفظ وترجع زي ما هي.
final class SessionTests: XCTestCase {

    private func session(expiresIn seconds: TimeInterval) -> Session {
        Session(access: "a", refresh: "r", uid: "u", email: "e@x.y",
                exp: Date().addingTimeInterval(seconds))
    }

    /// بند ٢٥٠ (الجلسة): التجديد قبل الانتهاء بدقيقة، مش بعده.
    /// السيناريو: توكن فاضل له ٣٠ ثانية والنداء بيتبعت، فالسيرفر بيرفضه في نص الشغل. المطلوب: أي
    /// جلسة فاضل لها أقل من دقيقة بتتحسب محتاجة تجديد قبل النداء، واللي فاضل لها ساعة لأ.
    func testASessionIsRefreshedBeforeItExpires() {
        XCTAssertTrue(session(expiresIn: 30).needsRefresh)
        XCTAssertTrue(session(expiresIn: 59).needsRefresh)
        XCTAssertFalse(session(expiresIn: 300).needsRefresh)
        XCTAssertTrue(session(expiresIn: -10).needsRefresh, "an expired session needs a refresh too")
    }

    /// الجلسة اللي بتتحفظ في الكيتشين لازم ترجع بنفس الحقول، وإلا الإيميل بيتوه بعد إعادة الفتح.
    func testASessionSurvivesTheTripThroughTheKeychain() throws {
        let original = session(expiresIn: 3600)
        let data = try JSONEncoder().encode(original)
        let back = try JSONDecoder().decode(Session.self, from: data)
        XCTAssertEqual(back.access, original.access)
        XCTAssertEqual(back.refresh, original.refresh)
        XCTAssertEqual(back.uid, original.uid)
        XCTAssertEqual(back.email, original.email)
    }
}
