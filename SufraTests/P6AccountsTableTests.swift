import XCTest
@testable import Sufra

/// ١٠٨ — جدول الحساب عمره ما بيظهر.
///
/// السيناريو (اتكتب قبل الكود): من «الحساب» اختار عرض «جدول» → الجدول يظهر، وصف كل ضابط فيه ست
/// أعمدة بتجمع على «الصافي». العيب كان اتنين: `showTable` عمرها ما بقت `true` (فالجدول كود ميت)،
/// والجدول نفسه ناقص «مرحّل» و«مدعوم» فالصف ماكانش بيجمع.
final class P6AccountsTableTests: XCTestCase {

    func testTheSixColumnsAddUpToTheNet() {
        // أكله ٦٣٣٫٧٥، نثرياته ٧٥، مدعوم عليه ٤٠، مرحّل من قبل ١٠٠، دفع ٤٠٠
        let net = AccountColumns.net(eaten: 633.75, incidentals: 75, subsidised: 40,
                                     carried: 100, paid: 400)
        XCTAssertEqual(net, 448.75, accuracy: 0.005)
        XCTAssertTrue(AccountColumns.addsUp([633.75, 75, 40, 100, -400], net: net))
    }

    func testTheOldColumnsDidNotAddUp() {
        // اللي كان معروض: أكل، نثريات+غاز، مدفوع، الصافي — من غير «مرحّل» و«مدعوم»
        let net = AccountColumns.net(eaten: 633.75, incidentals: 75, subsidised: 40,
                                     carried: 100, paid: 400)
        XCTAssertFalse(AccountColumns.addsUp([633.75, 75, -400], net: net),
                       "الجدول القديم ماكانش بيجمع، وده العيب نفسه")
    }

    func testARowWithNothingCarriedStillAddsUp() {
        let net = AccountColumns.net(eaten: 200, incidentals: 0, subsidised: 0,
                                     carried: 0, paid: 200)
        XCTAssertEqual(net, 0, accuracy: 0.005)
        XCTAssertTrue(AccountColumns.addsUp([200, 0, 0, 0, -200], net: net))
    }
}
