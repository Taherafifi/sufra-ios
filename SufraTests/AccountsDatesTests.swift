import XCTest
@testable import Sufra

/// تاريخ الدفعة وتاريخ التصفية: اليوم والفترة بيتكتبوا مع بعض.
///
/// `SpendDates.problem` بترفض يوم قبل بداية الشهر الحالي، وشاشة المصروف كانت الوحيدة اللي
/// بتسألها. الدفعة والتصفية كانوا بيمرّروا أي تاريخ على طول: دفعة بتاريخ من شهر مقفول بتتكتب،
/// والفلوس بتتحرك جوه شهر ما بقتش مفتوحة. التستات دي بتدوس على المسار الحقيقي (`payOfficer` /
/// `recordSettle`) على مستند ديمو محمّل فعلًا، وبتتأكد من حاجتين: الرفض، وإن **مفيش صف اتكتب**.
@MainActor
final class AccountsDatesTests: XCTestCase {

    /// مستند ديمو حقيقي: نفس اللي الشاشات بتقراه، والكتابة فيه بتقع في المستند زي السيرفر.
    private func loaded() -> AppModel {
        let m = AppModel()
        m.enterDemo(role: "owner")
        return m
    }

    /// الديمو فترته بتبدأ ٢٠٢٦-١٢-٠١، فاليوم ده من شهر قفل.
    private let closedDay = "2026-11-20"

    // MARK: - الدفعة

    func testAPaymentOnADayFromAClosedMonthIsRefusedAndWritesNoRow() async {
        let m = loaded()
        let before = m.doc.pays.count
        let ok = await m.payOfficer(officerID: "o1", amount: 50, date: closedDay,
                                    receivedBy: "الخزنة")
        XCTAssertFalse(ok, "الدفعة بتاريخ مقفول مااترفضتش")
        XCTAssertEqual(m.doc.pays.count, before, "الرفض حصل وصف دفعة اتكتب")
        XCTAssertEqual(m.error, SpendDates.problem(date: closedDay, periodStart: m.doc.perStart),
                       "الرفض طلع بجملة تانية غير اللي شاشة المصروف بتستخدمها")
        XCTAssertTrue((m.error ?? "").contains(closedDay),
                      "الجملة مش بتقول التاريخ اللي اترفض")
    }

    /// الضابط الآخر مش محتاج يبقى صح: الغرض هنا إن الرفض **مش** رفض تاريخ، عشان يبان إن الحماية
    /// مش بترفض كل حاجة. المقارنة مع جملة اليوم المقفول مش مع `nil`: `problem` بترجّع `nil`
    /// لليوم السليم، فمقارنة `m.error` بـ`nil` كانت بتنجح بالغلط في الحالتين (ران #٢٦٧).
    func testAPaymentInsideTheMonthIsNotRefusedForItsDate() async {
        let m = loaded()
        // يوم الديمو نفسه: `perStart` بيتزح مع النهاردة (DemoData.shifted)، فتاريخ ثابت بيطلع
        // قبل بداية الشهر بعد ما اليوم يتقدّم والدفعة تترفض بحجة الشهر المقفول.
        _ = await m.payOfficer(officerID: "o1", amount: 10, date: DemoData.today,
                               receivedBy: "الخزنة")
        XCTAssertNotEqual(m.error, SpendDates.problem(date: closedDay,
                                                      periodStart: m.doc.perStart),
                          "تاريخ جوّه الشهر اترفض بحجة إنه من شهر مقفول")
    }

    // MARK: - التصفية

    func testASettleOnADayFromAClosedMonthIsRefusedAndWritesNoRecord() async {
        let m = loaded()
        let before = m.doc.settles.count
        // صافي موجب: بيعدي فحص «حسابه خالص»، فالمرفوض هو التاريخ مش المبلغ
        let line = SettleLine(officerID: "o1", name: "محمود", balance: 200,
                              feePaid: 100, feeRequired: 100)
        let ok = await m.recordSettle(line, date: closedDay)
        XCTAssertFalse(ok, "التصفية بتاريخ مقفول مااترفضتش")
        XCTAssertEqual(m.doc.settles.count, before, "الرفض حصل وتصفية اتسجلت")
        XCTAssertEqual(m.error, SpendDates.problem(date: closedDay, periodStart: m.doc.perStart),
                       "الرفض طلع بجملة تانية غير اللي شاشة المصروف بتستخدمها")
    }
}
