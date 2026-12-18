import XCTest
@testable import Sufra

/// بند ٢٣٧: بعد إغلاق الاسترجاع بالسؤال، الكود اللي راجع من السيرفر بيتترجم لجملة، مش بيتعرض خام.
final class RecoveryClosedTests: XCTestCase {

    func testTheServerCodeIsTranslated() {
        XCTAssertNotNil(RecoveryClosed.message(for: "question_recovery_closed"))
        XCTAssertTrue(RecoveryClosed.message(for: "question_recovery_closed")!.contains("كود استرجاع"))
        XCTAssertNil(RecoveryClosed.message(for: "too_many_tries"),
                     "other refusals keep their own sentences")
        XCTAssertNil(RecoveryClosed.message(for: ""))
    }
}
