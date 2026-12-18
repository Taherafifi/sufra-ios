import XCTest
@testable import Sufra

/// ١٤٦ — الشاشة بتبان فاضية وهي بتحمّل.
///
/// السيناريو (اتكتب قبل الكود): «الوجبات» و«المشتريات» كانوا بيعرضوا «مفيش …» قبل ما البيانات
/// توصل. المطلوب: سطر تحميل لما القايمة فاضية والتحميل شغال، وسطر الفراغ لما التحميل يخلص فعلاً
/// والقايمة فاضية.
final class ListStateTests: XCTestCase {

    func testLoadingWinsOnlyWhenTheListIsEmpty() {
        XCTAssertTrue(ListState.showsLoading(isLoading: true, isEmpty: true))
        XCTAssertFalse(ListState.showsLoading(isLoading: true, isEmpty: false),
                       "تحديث شاشة فيها بيانات مايقلبهاش على سطر تحميل")
        XCTAssertFalse(ListState.showsLoading(isLoading: false, isEmpty: true),
                       "خلص التحميل وفاضية = سطر الفراغ، مش تحميل")
    }
}
