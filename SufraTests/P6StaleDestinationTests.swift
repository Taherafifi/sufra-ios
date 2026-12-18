import XCTest
@testable import Sufra

/// ١٦٧ — `navigationDestination(isPresented:)` بيقرا حالة قديمة.
///
/// السيناريو (اتكتب قبل الكود): دوس على «جرد موجّه» في المخزون، أو على شهر في الأرشيف، أو على
/// «مكانها» في المراقبة → الشاشة اللي اتقال عليها هي اللي تفتح. العيب: الـdestination closure
/// بيتبني من الجسم اللي ركّب الـmodifier، فالـ`@State` اللي جواه بيتقرا بقيمته *قبل* الدوسة: أول
/// دوسة بتفتح شاشة فاضية، وكل دوسة بعدها بتفتح اللي قبلها.
final class P6StaleDestinationTests: XCTestCase {

    /// The closure a body installs: it captures the slot, not a copy of its value, so reading it
    /// after the tap gives what the tap wrote.
    func testTheDestinationReadsWhatTheTapWrote() {
        let slot = RouteSlot<String>()
        let installedBeforeTheTap = { slot.route }
        XCTAssertNil(installedBeforeTheTap(), "قبل الدوسة مفيش وجهة")
        slot.put("stocktake")
        XCTAssertEqual(installedBeforeTheTap(), "stocktake",
                       "الوجهة اللي بتتبني بعد الدوسة لازم تكون اللي اتداس عليها")
    }

    func testASecondTapReplacesTheDestination() {
        let slot = RouteSlot<String>()
        slot.put("stocktake")
        slot.put("suggest")
        XCTAssertEqual(slot.route, "suggest")
    }

    func testClosingTheScreenClearsTheSlot() {
        let slot = RouteSlot<String>()
        slot.put("stocktake")
        slot.clear()
        XCTAssertFalse(slot.isSet, "بعد الرجوع مفيش وجهة معلّقة، فالدوسة الجديدة بتبدأ من الأول")
        XCTAssertNil(slot.route)
    }
}
