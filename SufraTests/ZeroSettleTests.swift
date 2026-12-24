import XCTest
@testable import Sufra

/// تصفية الصفر: الضابط اللي كل أرقامه صفر لسه محتاج سطر تصفية قبل ما يخرج، ولازم يكون عنده
/// طريق يعمله من الشاشة — وإلا الرفض بيحبسه للأبد.
@MainActor
final class ZeroSettleTests: XCTestCase {

    /// ديمو معدّل: ضابط واحد بأرقام صفر، ومفيش وجبات ولا حركات.
    private func zeroOfficerModel(custody: Bool = false) -> AppModel {
        let m = AppModel()
        m.enterDemo(role: "owner")
        var raw = m.rawDoc
        raw["officers"] = [["id": "o1", "name": "سالم", "dep": 0, "req": 0, "ph": "", "pat": [:], "from": ""]]
        raw["meals"] = [[String: Any]]()
        raw["deps"] = [[String: Any]]()
        raw["pays"] = [[String: Any]]()
        raw["sp"] = [[String: Any]]()
        raw["settle"] = [[String: Any]]()
        raw["buys"] = [[String: Any]]()
        raw["cl"] = custody
            // يوم الديمو نفسه، مش تاريخ ثابت: تواريخ الديمو بتتزح مع النهاردة (DemoData.shifted).
            ? [["id": "c1", "k": "adv", "who": "سالم", "to": "", "a": 200, "d": DemoData.today,
                "p": 3, "by": "", "note": "", "sg": "", "oid": "o1"]]
            : [[String: Any]]()
        raw["short"] = [[String: Any]]()
        m.applyDemo(raw)
        return m
    }

    /// (١) حسابه خالص → الحذف مرفوض قبل التصفية.
    func testAZeroOfficerCannotLeaveBeforeAZeroSettle() {
        let m = zeroOfficerModel()
        XCTAssertFalse(OfficerEngine.deleteProblems(m.doc, officerID: "o1").isEmpty,
                       "خرج من غير تصفية")
    }

    /// (٢) بعد «اقفل حسابه» من الشاشة → الحساب مقفول والخروج مسموح، والخزنة ما اتحركتش.
    func testClosingAtZeroLetsHimLeaveAndMovesNoMoney() async {
        let m = zeroOfficerModel()
        let cashBefore = FinanceEngine.cash(m.doc)

        let ok = await m.recordZeroSettle(officerID: "o1", name: "سالم", date: m.today)

        XCTAssertTrue(ok, "التصفية الصفر ما اتسجلتش: \(m.error ?? "")")
        XCTAssertTrue(SettleEngine.closedByPaidSettle(m.doc, officerID: "o1"),
                      "مفيش تصفية مدفوعة بعد القفل")
        XCTAssertEqual(FinanceEngine.cash(m.doc), cashBefore, accuracy: 0.001,
                       "تصفية صفر حرّكت الخزنة")
        XCTAssertTrue(OfficerEngine.deleteProblems(m.doc, officerID: "o1").isEmpty,
                      "لسه مرفوض بعد القفل: \(OfficerEngine.deleteProblems(m.doc, officerID: "o1"))")
    }

    /// (٣) عهدة مفتوحة = مرفوض، ولو الرصيد صفر. الرسالة بتسمّي العهدة.
    func testAZeroSettleIsRefusedWhileACustodyIsOpen() async {
        let m = zeroOfficerModel(custody: true)
        let ok = await m.recordZeroSettle(officerID: "o1", name: "سالم", date: m.today)
        XCTAssertFalse(ok, "قفل الحساب عدّى وفيه عهدة مفتوحة")
        XCTAssertTrue((m.error ?? "").contains("عهدة"), m.error ?? "")
    }

    /// (٤) المسار العادي لسه بيرفض الصافي صفر — الطريق ده صريح، مش اتفتح على الشاشة بالغلط.
    func testTheOrdinaryRecordStillRefusesZero() async {
        let m = zeroOfficerModel()
        let line = SettleLine(officerID: "o1", name: "سالم", balance: 0, feePaid: 0, feeRequired: 0)
        let ok = await m.recordSettle(line, date: m.today)
        XCTAssertFalse(ok)
        XCTAssertEqual(m.error, "حسابه خالص، مفيش تصفية تتسجل.")
        XCTAssertFalse(SettleEngine.closedByPaidSettle(m.doc, officerID: "o1"))
    }
}
