import XCTest
@testable import Sufra

/// مشروع التطبيق: الافتراضي هو الإنتاج، والتبديل في نسخة الاختبار بس.
///
/// الخاصية المهمة اللي بتتستّر هنا هي اللي مابتتستّرش ببناء release: **الـrelease بيتجاهل أي
/// تبديل** — `resolve(allowOverride: false, …)` بترجّع الافتراضي حتى لو الأدمن كتب عنوان ومفتاح.
final class SupabaseTargetTests: XCTestCase {

    private let stagingURL = "https://stagingprojectref.supabase.co"
    private let stagingKey = "staging-anon-key"

    /// الإنتاج بيتجاهل التبديل: نفس العنوان ونفس المفتاح ونفس الحالة، مهما كانت المدخلات.
    func testTheReleasePathIgnoresAnyOverride() {
        let out = SupabaseTarget.resolve(allowOverride: false, url: stagingURL, key: stagingKey)
        XCTAssertEqual(out.url, Config.supabaseURL)
        XCTAssertEqual(out.anonKey, Config.anonKey)
        XCTAssertFalse(out.isOverride)
        XCTAssertEqual(out, SupabaseTarget.production)
    }

    /// نسخة الاختبار بتستخدم التبديل لما يكون مظبوط وسليم.
    func testTheTestBuildUsesAValidOverride() {
        let out = SupabaseTarget.resolve(allowOverride: true, url: stagingURL, key: stagingKey)
        XCTAssertEqual(out.url.absoluteString, stagingURL)
        XCTAssertEqual(out.anonKey, stagingKey)
        XCTAssertTrue(out.isOverride)
        XCTAssertEqual(out.label, "stagingprojectref")
    }

    /// فاضي = الإنتاج. مش عنوان فاضي ومفتاح فاضي.
    func testAnEmptyOverrideFallsBackToProduction() {
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: "", key: ""),
                       SupabaseTarget.production)
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: "   ", key: stagingKey),
                       SupabaseTarget.production)
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: stagingURL, key: "  "),
                       SupabaseTarget.production)
    }

    /// عنوان مش سليم (مش https، أو من غير دومين) = الإنتاج، مش محاولة على نص.
    func testABrokenOverrideFallsBackToProduction() {
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true,
                                              url: "http://insecure.supabase.co",
                                              key: stagingKey),
                       SupabaseTarget.production)
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: "not a url", key: stagingKey),
                       SupabaseTarget.production)
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: "https://localhost",
                                              key: stagingKey),
                       SupabaseTarget.production)
    }

    /// المحفوظ محليًا: بيتحفظ، بيتقرا، ويتشال — والرجوع بعد المسح هو الإنتاج.
    func testSavingAndClearingTheOverride() {
        defer { SupabaseTarget.clear() }
        SupabaseTarget.clear()
        XCTAssertFalse(SupabaseTarget.current.isOverride)
        SupabaseTarget.save(url: stagingURL, anonKey: stagingKey)
        XCTAssertTrue(SupabaseTarget.current.isOverride)
        XCTAssertEqual(SupabaseTarget.current.label, "stagingprojectref")
        SupabaseTarget.clear()
        XCTAssertEqual(SupabaseTarget.current, SupabaseTarget.production)
    }

    /// الافتراضي نفسه ما اتغيّرش: لسه مشروع الإنتاج بنفس الـref.
    func testTheDefaultIsStillTheProductionProject() {
        XCTAssertEqual(SupabaseTarget.production.url.absoluteString,
                       "https://rooooavlrrlveuznoxul.supabase.co")
        XCTAssertEqual(SupabaseTarget.ref(of: Config.supabaseURL), "rooooavlrrlveuznoxul")
        XCTAssertFalse(SupabaseTarget.indicator(SupabaseTarget.production).isEmpty)
        XCTAssertTrue(SupabaseTarget.indicator(SupabaseTarget.production).contains("الإنتاج"))
    }
}
