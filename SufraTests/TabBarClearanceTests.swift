import XCTest
@testable import Sufra

/// The floating bar sits over the bottom of every list screen, and a row under it reports itself
/// hittable while the tap lands on the bar. Item 262: the «تقفيل اليوم» tile at the end of الرئيسية
/// was measured inside the bar's band in two runs, and a tap on it did nothing.
///
/// The UI tests decide a row is clear when its bottom is at least 140 points above the bottom of the
/// window (`Items44Batch3Tests.reveal`, `SufraShotsCoverageTests.reveal`). The inset has to be
/// larger than that, or the row is reachable to the eye and not to the finger.
final class TabBarClearanceTests: XCTestCase {

    func testTheInsetClearsTheBarWithRoomForATap() {
        XCTAssertGreaterThan(Layout.tabBarClearance, 140,
                             "the last row has to end above the band the UI tests call the bar's")
    }

    /// The bar is 58 points tall and sits 19 above the bottom edge (the measurement in Layout), so
    /// the inset has to clear that on its own, never mind the tap margin.
    func testTheInsetIsTallerThanTheBarItself() {
        XCTAssertGreaterThan(Layout.tabBarClearance, 58 + 19)
    }
}
