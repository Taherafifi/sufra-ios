import XCTest
@testable import Sufra

/// ١٣٠ — فحص «الأرقام والتاريخ بالعربي» دايماً ناجح.
///
/// السيناريو (اتكتب قبل الكود): الشاشة كانت بتبني الفورماتير وتطبع ناتجه وتحط «تمام» في كل
/// الأحوال. المطلوب إن الفحص يحكم: على جهاز بلغته العربية لازم «تمام»، وعلى جهاز رجّع أرقام
/// لاتينية لازم «تحذير» والنص يقول إن اللي طلع لاتيني — مش يطبع الناتج ويطمن.
final class DeviceCheckFiguresTests: XCTestCase {

    private let day = Date(timeIntervalSince1970: 1_797_000_000)

    func testArabicLocalePasses() {
        let result = DeviceCheckFigures.arabic(now: day, locale: "ar_EG")
        XCTAssertEqual(result.level, "ok", result.detail)
        XCTAssertTrue(result.detail.contains("١"), "الأرقام لازم تطلع هندية عربية: " + result.detail)
        XCTAssertFalse(result.detail.contains("لاتينية"), result.detail)
    }

    func testLatinLocaleWarnsAndSaysWhy() {
        let result = DeviceCheckFigures.arabic(now: day, locale: "en_US")
        XCTAssertEqual(result.level, "warn", "جهاز بيرجّع أرقام لاتينية ماينفعش ياخد «تمام»: " + result.detail)
        XCTAssertTrue(result.detail.contains("1,234.5"), result.detail)
        XCTAssertTrue(result.detail.contains("لاتينية"), result.detail)
    }
}
