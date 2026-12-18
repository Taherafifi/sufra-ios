import XCTest
@testable import Sufra

/// ١٣١ و١٣٢ — كلام لوحة «مراجعة الأرقام» ووقت آخر فحص.
///
/// السيناريو (اتكتب قبل الكود):
/// - ١٣١: شاشة فيها اختلافات ماينفعش يطلع تحتها «الفحص ما لقاش ملاحظات محتاجة انتباهك»؛
///   والسطر لازم يطابق العنوان (فاضي = تطمين، فيه اختلافات = عددها).
/// - ١٣٢: «آخر فحص» لازم يقول وقت؛ ومن غير وقت مسجّل بيقول كده صريح بدل ما يسيب خانة فاضية.
final class AuditHeroTests: XCTestCase {

    func testCleanAuditReassures() {
        let lines = AuditEngine.heroLines(brokenChecks: 0, findings: 0)
        XCTAssertEqual(lines.title, "كل الأرقام متسقة")
        XCTAssertEqual(lines.subtitle, "الفحص ما لقاش ملاحظات محتاجة انتباهك")
    }

    func testAuditWithFindingsDoesNotSayItFoundNothing() {
        let lines = AuditEngine.heroLines(brokenChecks: 2, findings: 5)
        XCTAssertEqual(lines.title, "في 2 فحوص فيهم اختلاف")
        XCTAssertEqual(lines.subtitle, "الفحص لقى 5 ملاحظة — التفاصيل تحت")
        XCTAssertFalse(lines.subtitle.contains("ما لقاش"))
    }

    func testOneBrokenCheckAndOneFindingReadAsOne() {
        let lines = AuditEngine.heroLines(brokenChecks: 1, findings: 1)
        XCTAssertEqual(lines.title, "في فحص واحد فيه اختلاف")
        XCTAssertEqual(lines.subtitle, "الفحص لقى ملاحظة واحدة — التفاصيل تحت")
    }

    /// ١٦٣ — الفحوص السبعة سليمة والمراقبة عندها ملاحظات: اللوحة ماينفعش تقول «كل الأرقام متسقة».
    func testFindingsFromTheMonitorAreNotAnAllClear() {
        let lines = AuditEngine.heroLines(brokenChecks: 0, findings: 3)
        XCTAssertEqual(lines.title, "في 3 ملاحظة من المراقبة")
        XCTAssertFalse(lines.subtitle.contains("ما لقاش"), lines.subtitle)
        XCTAssertTrue(lines.subtitle.contains("المراقبة"), lines.subtitle)
    }

    func testNoRunYetSaysSo() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(AuditEngine.lastRunText(nil, now: now), "لسه ما اتعملش فحص على الجهاز ده")
        XCTAssertEqual(AuditEngine.lastRunText(0, now: now), "لسه ما اتعملش فحص على الجهاز ده")
    }

    func testTodayAndYesterdayAndOlderAreNamed() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let today = AuditEngine.lastRunText(now.addingTimeInterval(-600).timeIntervalSince1970, now: now)
        XCTAssertTrue(today.hasPrefix("النهاردة "), today)

        let yesterday = AuditEngine.lastRunText(now.addingTimeInterval(-86_400).timeIntervalSince1970, now: now)
        XCTAssertTrue(yesterday.hasPrefix("أمس "), yesterday)

        let older = AuditEngine.lastRunText(now.addingTimeInterval(-5 * 86_400).timeIntervalSince1970, now: now)
        XCTAssertFalse(older.hasPrefix("النهاردة"), older)
        XCTAssertFalse(older.hasPrefix("أمس"), older)
        XCTAssertTrue(older.contains("·"), older)
    }
}
