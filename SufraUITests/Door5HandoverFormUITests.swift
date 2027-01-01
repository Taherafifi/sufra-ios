import XCTest

/// باب ٥ — شاشة «تسليم ميس» (`CustodyHandoverView`، `more.custodyhandover`).
///
/// **مفيش متغيّر ديمو هنا**: الشاشة بتفتح من المزيد زي أي شاشة، والحقول اللي بيتثبتوا ظاهرين في
/// حالة الديمو العادية. سبب التوقف المسجّل في الخريطة («محتاج تسليم قائم») مش مطابق للكود —
/// الشاشة دي مش محتاجة تسليم قائم عشان الحقول تظهر، و`SUFRA_DEMO_HANDOVER` بيعمل حاجة تانية
/// خالص (بيحوّل المالك لنائب بعد تسليم، مش بيعمل صف تسليم).
///
/// البنود اللي بيتثبتها (أرقام السطور من `Sufra/HandoversView.swift`):
/// :315 «التاريخ» · :324 «ملاحظة»
///
/// **مش مكتوبين هنا** لأنهم مش قابلين للتمييز بالنص على الشاشة دي:
/// :183 «اختار» (بند جوّه منيو كبسولة الضابط) و:189 «اختار» (نص الكبسولة نفسها) و:298 «اختار»
/// (خيار جوّه `Picker` المسلِّم) — تلات عناصر بنفس النص «اختار» على نفس الشاشة، ومفيش
/// `accessibilityIdentifier` على أي منهم، فأي استعلام بيلاقي واحد منهم مش بيثبت التاني.
/// كمان :104 «التاريخ» (لابل `InlineDayPicker`) بيتفتح بعد الدوس على زرار التاريخ، وساعتها
/// النص «التاريخ» بيبقى موجود مرتين على الشاشة (:87 زرار التاريخ و:104 البيكر).
final class Door5HandoverFormUITests: XCTestCase {

    private func openCustodyHandover(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow("more.custodyhandover", title: "تسليم ميس") } catch { return false }
        return app.navigationBars["تسليم ميس"].waitForExistence(timeout: 40)
    }

    func testTheCustodyHandoverFormRecordsItsDateAndNote() {
        let app = door5DemoOwner()
        guard openCustodyHandover(app) else { return XCTFail("«تسليم ميس» مافتحتش من المزيد") }

        door5Record(app, .text, "التاريخ", file: "HandoversView.swift", line: 315)
        door5Record(app, .text, "ملاحظة", file: "HandoversView.swift", line: 324)
        door5Finish("تسليم ميس")
    }
}
