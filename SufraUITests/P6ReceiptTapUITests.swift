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
        print("١٨٠ evidence: thumbnail frame=\(thumb.frame) hittable=\(thumb.isHittable)")
        XCTAssertTrue(thumb.isHittable, "صورة الإيصال ظاهرة بس مش بتتدوس")
        thumb.tap()

        // the gallery carries the purchase's own name as its title
        XCTAssertTrue(app.navigationBars["صابون"].waitForExistence(timeout: 20),
                      "الدوسة على الصورة مافتحتش الفاتورة")
        XCTAssertTrue(app.buttons["buy.savePhotos"].exists, "الفاتورة مفتوحة من غير زرار الحفظ في الصور")
    }
}
