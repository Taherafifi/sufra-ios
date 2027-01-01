import XCTest

/// باب ٥ — مسح شاشة «التقفيل» (ClosingView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM ClosingView.swift:<سطر> PASS|FAIL.
final class Door5SweepClosingViewUITests: XCTestCase {

    func testTheClosingViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "التقفيل", id: "more.closing") else {
            return XCTFail("«التقفيل» مش في المزيد")
        }
        _ = app.navigationBars["التقفيل"].waitForExistence(timeout: 40)
        door5Record(app, .text, "عدّ الخزنة", file: "ClosingView.swift", line: 56)
        door5Record(app, .text, "أساسي الميس المدفوع فعلاً", file: "ClosingView.swift", line: 77)
        door5Record(app, .text, "أساسي الميس اللي لسه واقف: اللي دفعوه وما أكلوهوش لسه. تصفية اتدفعت بتقفله هو كمان، لأن الفلوس اللي كان بيحتفظ بيها الميس خرجت وقتها.", file: "ClosingView.swift", line: 81)
        door5Record(app, .text, "ليّا", file: "ClosingView.swift", line: 89)
        door5Record(app, .text, "عليّا", file: "ClosingView.swift", line: 112)
        door5Record(app, .text, "ليّا = الكاش + البضاعة + النثريات المتبقية + الغاز + العهدة + اللي على العساكر + اللي على الضباط قبل أساسي الميس اللي دفعوه، بما فيهم اللي مرحّل عليهم من الشهر اللي فات + اللي على ضابط مشي. «قبل أساسي الميس» مقصودة: اللي دفعه واقف على الناحية التانية في «أساسي الميس اللي دخل الخزنة»، فلو اتخصم هنا كمان يبقى محسوب مرتين. وده غير «متبقى على الضباط» في الرئيسية: هناك السؤال هو اللي لسه بيتحصّل بعد الدفعة المقدّمة. عليّا = اللي للموردين. الفرق بينهم فلوس الميس، وهو نفسه أساسي الميس اللي لسه واقف + الرصيد المرحّل − الهالك − الضيوف.", file: "ClosingView.swift", line: 147)
        door5Record(app, .button, "سجّل عجز الجرد لو في فرق", file: "ClosingView.swift", line: 155)
        door5Record(app, .text, "لو العدّ مختلف، الفرق بيتسجل قيد باسمه (عجز جرد) — يتسجل مش يتفسر.", file: "ClosingView.swift", line: 165)
        door5Record(app, .text, "التقفيل", file: "ClosingView.swift", line: 171)
        door5Shot(app, "التقفيل")
        door5Finish("التقفيل")
    }
}
