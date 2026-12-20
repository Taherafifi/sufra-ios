import XCTest

/// ١٨٠ — «دوس على صورة الفاتورة» والصور مالهاش دوسة.
///
/// The promise was in the code (`BuyDetailView`: «الفاتورة الأصلية بتتفتح بالدوس على صورتها») and
/// the photo was a plain Image. The demo seeds one receipt (`phdemo1` on «صابون»), so this is a tap
/// that has to open the gallery, not a check that a picture exists.
final class P6ReceiptTapUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test180TappingTheReceiptThumbnailOpensTheGallery() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        guard app.tapTab("المشتريات") else {
            XCTFail("المشتريات tab never appeared"); return
        }

        let thumb = app.buttons["buy.photoThumb"].firstMatch
        guard thumb.waitForExistence(timeout: 30) else {
            throw XCTSkip("مفيش مشترى بصورة إيصال في الديمو")
        }
        // ران ٢٥٣: الصورة كانت على ٧٨٨ من ٨٥٢، يعني نصها تحت الشريط العايم اللي بيبدأ على ~٧٧٩،
        // و`isHittable` قالت true والدوسة وقعت على الشريط ومفيش شيت اتفتح (`sheets=0`). بنسحب
        // القايمة لحد ما الصورة تبقى بعيدة عن آخر الشاشة بـ١٤٠ نقطة (نفس قاعدة باقي التستات).
        for _ in 0..<6 where !(thumb.exists && thumb.isHittable
                               && thumb.frame.maxY < app.windows.firstMatch.frame.maxY - 140) {
            app.swipeUp()
            sleep(1)
        }
        let atTap = "thumb frame=\(thumb.frame) hittable=\(thumb.isHittable) window=\(app.windows.firstMatch.frame)"
        XCTAssertTrue(thumb.isHittable, "صورة الإيصال ظاهرة بس مش بتتدوس — " + atTap)
        thumb.tap()

        // the gallery carries the purchase's own name as its title
        if !app.navigationBars["صابون"].waitForExistence(timeout: 20) {
            // التشخيص في الرسالة نفسها: print من process التست مابيوصلش للوج
            let bars = app.navigationBars.allElementsBoundByIndex.map { $0.identifier }
            let seen = app.buttons["buy.savePhotos"].exists
            XCTFail("الدوسة على الصورة مافتحتش الفاتورة — " + atTap
                    + " bars=\(bars) savePhotos=\(seen) sheets=\(app.sheets.count)")
            return
        }
        XCTAssertTrue(app.buttons["buy.savePhotos"].exists, "الفاتورة مفتوحة من غير زرار الحفظ في الصور")
    }
}
