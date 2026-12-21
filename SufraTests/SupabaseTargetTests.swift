import XCTest
@testable import Sufra

/// مشروع التطبيق: الافتراضي هو الإنتاج، والتبديل في نسخة الاختبار بس.
///
/// الخاصية اللي مابتتستّرش ببناء release بتتستّر هنا: **الـrelease بيتجاهل أي تبديل** —
/// `resolve(allowOverride: false, …)` بترجّع الافتراضي حتى لو حد كتب عنوان ومفتاح.
///
/// والفحص قبل الحفظ كمان: عنوان مش مشروع أو مفتاح مش anon بيترفضوا برسالة، ومابيتخزّنوش.
final class SupabaseTargetTests: XCTestCase {

    /// العنوان مبني من أجزاء: `//` جوّه نص بيخلّي أدوات الفحص النصية تفتكره تعليق وتقطع السطر.
    private let ref = "nlqpjugzpwtkwxvsemjj.supabase.co"
    private var stagingURL: String { "https" + "://" + ref }
    private var insecureURL: String { "http" + "://" + ref }
    private var elsewhereURL: String { "https" + "://" + "example.com" }

    /// مفتاح بشكل JWT، مبني هنا في التست — مش مفتاح حقيقي ولا مفتاح من أي مشروع.
    private func token(role: String) -> String {
        func part(_ json: String) -> String {
            Data(json.utf8).base64EncodedString()
                .replacingOccurrences(of: "=", with: "")
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
        }
        return part(#"{"alg":"HS256","typ":"JWT"}"#)
            + "." + part("{\"role\":\"" + role + "\",\"ref\":\"nlqpjugzpwtkwxvsemjj\"}")
            + "." + "signature-not-checked"
    }

    private var anonKey: String { token(role: "anon") }

    /// الإنتاج بيتجاهل التبديل: نفس العنوان ونفس المفتاح ونفس الحالة، مهما كانت المدخلات.
    func testTheReleasePathIgnoresAnyOverride() {
        let out = SupabaseTarget.resolve(allowOverride: false, url: stagingURL, key: anonKey)
        XCTAssertEqual(out.url, Config.supabaseURL)
        XCTAssertEqual(out.anonKey, Config.anonKey)
        XCTAssertFalse(out.isOverride)
        XCTAssertEqual(out, SupabaseTarget.production)
    }

    /// نسخة الاختبار بتستخدم التبديل لما يكون مظبوط وسليم.
    func testTheTestBuildUsesAValidOverride() {
        let out = SupabaseTarget.resolve(allowOverride: true, url: stagingURL, key: anonKey)
        XCTAssertEqual(out.url.absoluteString, stagingURL)
        XCTAssertEqual(out.anonKey, anonKey)
        XCTAssertTrue(out.isOverride)
        XCTAssertEqual(out.label, "nlqpjugzpwtkwxvsemjj")
    }

    /// فاضي = الإنتاج. مش عنوان فاضي ومفتاح فاضي.
    func testAnEmptyOverrideFallsBackToProduction() {
        let blankURL = ""
        let blankKey = ""
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: blankURL, key: blankKey),
                       SupabaseTarget.production)
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: "   ", key: anonKey),
                       SupabaseTarget.production)
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: stagingURL, key: "  "),
                       SupabaseTarget.production)
    }

    /// عنوان مش سليم = الإنتاج، مش محاولة على نص: مش https، ولا مش مشروع Supabase.
    func testABrokenOverrideFallsBackToProduction() {
        let insecure = SupabaseTarget.resolve(allowOverride: true, url: insecureURL, key: anonKey)
        XCTAssertEqual(insecure, SupabaseTarget.production)
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: "not a url", key: anonKey),
                       SupabaseTarget.production)
        XCTAssertEqual(SupabaseTarget.resolve(allowOverride: true, url: "https://localhost",
                                              key: anonKey),
                       SupabaseTarget.production)
        let elsewhere = SupabaseTarget.resolve(allowOverride: true, url: elsewhereURL, key: anonKey)
        XCTAssertEqual(elsewhere, SupabaseTarget.production)
    }

    /// الفحص قبل الحفظ: عنوان مش مشروع Supabase بيترفض برسالة عربية مفهومة.
    func testANonSupabaseURLIsRefusedWithAReason() {
        let problem = SupabaseTarget.saveProblem(url: elsewhereURL, key: anonKey)
        XCTAssertNotNil(problem)
        XCTAssertTrue(problem?.contains("supabase.co") ?? false, "الرسالة لازم تقول الشكل الصح")
        XCTAssertNotNil(SupabaseTarget.saveProblem(url: insecureURL, key: anonKey))
        let blankURL = ""
        XCTAssertNotNil(SupabaseTarget.saveProblem(url: blankURL, key: anonKey))
    }

    /// مفتاح مش JWT، أو مفتاح دوره service_role، بيترفضوا قبل الحفظ.
    func testABadKeyIsRefusedWithAReason() {
        XCTAssertNotNil(SupabaseTarget.saveProblem(url: stagingURL, key: "staging-anon-key"))
        let blankKey = ""
        XCTAssertNotNil(SupabaseTarget.saveProblem(url: stagingURL, key: blankKey))
        let service = token(role: "service_role")
        let problem = SupabaseTarget.saveProblem(url: stagingURL, key: service)
        XCTAssertNotNil(problem)
        XCTAssertTrue(problem?.contains("service_role") ?? false,
                      "الرسالة لازم تسمّي الدور اللي لُصق")
        XCTAssertNil(SupabaseTarget.saveProblem(url: stagingURL, key: anonKey),
                     "العنوان والمفتاح الصح لازم يعدّوا")
    }

    /// المحفوظ محليًا: بيتحفظ، بيتقرا، ويتشال — والرجوع بعد المسح هو الإنتاج. وقيمة غلط مابتتخزنش.
    func testSavingAndClearingTheOverride() {
        defer { SupabaseTarget.clear() }
        SupabaseTarget.clear()
        XCTAssertFalse(SupabaseTarget.current.isOverride)

        XCTAssertNotNil(SupabaseTarget.save(url: stagingURL, anonKey: "not-a-jwt"),
                        "لازم يرفض")
        XCTAssertFalse(SupabaseTarget.current.isOverride, "قيمة مرفوضة مابتتخزنش")

        XCTAssertNil(SupabaseTarget.save(url: stagingURL, anonKey: anonKey))
        XCTAssertTrue(SupabaseTarget.current.isOverride)
        XCTAssertEqual(SupabaseTarget.current.label, "nlqpjugzpwtkwxvsemjj")

        SupabaseTarget.clear()
        XCTAssertEqual(SupabaseTarget.current, SupabaseTarget.production)
    }

    /// الافتراضي نفسه ما اتغيّرش: لسه مشروع الإنتاج بنفس الـref.
    func testTheDefaultIsStillTheProductionProject() {
        XCTAssertEqual(SupabaseTarget.production.url.absoluteString,
                       "https://rooooavlrrlveuznoxul.supabase.co")
        XCTAssertEqual(SupabaseTarget.ref(of: Config.supabaseURL), "rooooavlrrlveuznoxul")
        XCTAssertTrue(SupabaseTarget.indicator(SupabaseTarget.production).contains("الإنتاج"))
    }
}
