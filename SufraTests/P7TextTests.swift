import XCTest
@testable import Sufra

/// م٧ — نصوص وشكل: البنود اللي بتتصلح في جملة أو سطر.
///
/// التستات هنا بتقرا النص من مكانه في الكود مش من الشاشة، لأن الـunit مابيشوفش الشاشة.
/// عشان كده كل جملة بتتصلح بتتحوّل ثابت في نوعها، والتست بيمسك الغلطة لو رجعت تاني.
/// الدليل البصري (لقطة قبل وبعد) بيتولد من ران الواجهة اللي بيمشي مع نفس الكوميت.
final class P7TextTests: XCTestCase {

    // MARK: - ١٩٧ — غلطة مطبعية ظاهرة في تقفيل اليوم

    /// «هينب بان» كانت مطبوعة تحت خانة العدّ. الصح «هيبان».
    func test197DayCloseCountHintIsSpelledRight() {
        let hint = DailyCloseView.countHint
        XCTAssertTrue(hint.contains("هيبان"), "جملة تقفيل اليوم لازم تقول «هيبان»")
        XCTAssertFalse(hint.contains("هينب"), "«هينب بان» غلطة مطبعية، مش كلمة")
    }

    /// الجملة نفسها لسه بتقول اللي كانت بتقوله: الفرق بيظهر هنا، وسيبها فاضية لو مش عايز تعدّ.
    func test197DayCloseCountHintStillSaysWhatItMeant() {
        let hint = DailyCloseView.countHint
        XCTAssertTrue(hint.contains("الفرق بين العدّ والدفتر"))
        XCTAssertTrue(hint.contains("قبل التقفيل"))
        XCTAssertTrue(hint.contains("سيبها فاضية"))
    }
}
