import XCTest
@testable import Sufra

/// ١٣٣ — «مكانها: X» شيب نص ومش باب.
///
/// السيناريو (اتكتب قبل الكود): في «مراجعة الأرقام»، «مكانها: الخزنة» بتتداس وتوديه للخزنة. العيب:
/// الشيب كان نص للقراءة. الخريطة في `FindingDoor`، والتست بيتأكد إن كل مكان بيكتبه المحرك وراه شاشة،
/// وإن مكان مالوش شاشة يفضل شيب عادي.
final class P6FindingDoorTests: XCTestCase {

    /// كل مكان بيكتبه المحرك لازم يكون وراه باب. اللستة دي من `AuditEngine` و`MonitorEngine` نفسهم.
    private let places = ["الإعدادات", "التحصيل", "الضباط", "المخزون", "المشتريات",
                          "الموردين", "الوجبات", "تقفيل اليوم", "دفتر الخزنة", "غاز الأنبوبة"]

    func testEveryPlaceTheEnginesWriteHasADoor() {
        for place in places {
            XCTAssertNotNil(FindingDoor.door(for: place), "«\(place)» مالهاش شاشة")
        }
    }

    func testADoorLeadsToItsOwnPlace() {
        for door in FindingDoor.allCases {
            XCTAssertEqual(FindingDoor.door(for: door.place), door,
                           "الخريطة لازم ترجع لنفس الباب")
        }
    }

    func testAPlaceWithNoScreenStaysALabel() {
        XCTAssertNil(FindingDoor.door(for: "حاجة مش موجودة"))
        XCTAssertNil(FindingDoor.door(for: ""))
    }

    func testThePlaceIsReadWithItsWhitespace() {
        XCTAssertEqual(FindingDoor.door(for: "  دفتر الخزنة  "), .cashbook)
    }
}
