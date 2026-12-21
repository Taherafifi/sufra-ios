import Foundation

/// جولة سريعة: the five steps a new manager walks in his first week, in this app's own words. The
/// web app shows the same five steps in the same order; each one here also opens the screen it
/// talks about, so the tour is a way in and not a wall of text.
struct TourStep: Identifiable {

    /// The screen a step opens.
    enum Place {
        case officers
        case purchases
        case meals
        case collection
        case monthClose
    }

    let id: Int
    let title: String
    let body: String
    let place: Place
    /// what the button that opens the screen says
    let action: String
}

enum TourEngine {

    /// Where "he has seen it" is kept on this phone.
    static let storeKey = "sufra.tourDone"

    /// The five steps, in the order the web app walks them: the roll, the purchases, a meal, the
    /// money in, and the close.
    static let steps: [TourStep] = [
        TourStep(id: 0,
                 title: "1. ضيف الضباط",
                 body: "من «الضباط» اكتب الأسماء، كل اسم في سطر، والرقم اختياري بعد فاصلة. أساسي الميس ليه مبلغ افتراضي، وأي ضابط ممكن يكون ليه مبلغه هو.",
                 place: .officers,
                 action: "افتح الضباط"),
        TourStep(id: 1,
                 title: "2. سجّل المشتريات",
                 body: "من «المشتريات»: الصنف والكمية والسعر. اختار «آجل» أو «دفعت جزء» لو لسه ما اتدفعش، أو «من عهدة» لو اللي اشترى معاه عهدة.",
                 place: .purchases,
                 action: "افتح المشتريات"),
        TourStep(id: 2,
                 title: "3. سجّل وجبة",
                 body: "من «الوجبات»: اختار المكونات (شراء أو صرف) وعلّم مين أكل. التكلفة بتتقسم لوحدها على اللي أكلوا، والضابط اللي في إجازة بيتشال لوحده.",
                 place: .meals,
                 action: "سجّل وجبة"),
        TourStep(id: 3,
                 title: "4. حصّل الفلوس",
                 body: "من «التحصيل» سجّل اللي كل ضابط دفعه مرة واحدة. و«الحساب» فيه كشف كل ضابط، وتقدر تجهّزه وتبعتهوله.",
                 place: .collection,
                 action: "افتح التحصيل"),
        TourStep(id: 4,
                 title: "5. اقفل الشهر",
                 body: "آخر الشهر: «قفل الشهر» بيمشي معاك خطوة خطوة، وخد نسخة احتياطية. ولو الشاشات كتير عليك فعّل «الوضع المبسّط» من الإعدادات.",
                 place: .monthClose,
                 action: "افتح معالج القفل")
    ]

    /// Whether he has already walked the tour (or skipped it). Until then الرئيسية offers it.
    static func done(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: storeKey)
    }

    /// He finished it or skipped it: it stops being offered on الرئيسية, and الدليل opens it again
    /// whenever he wants it.
    static func finish(_ defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: storeKey)
    }

    /// Offering it again, for a phone that changed hands or a manager who wants a second look.
    static func restart(_ defaults: UserDefaults = .standard) {
        defaults.set(false, forKey: storeKey)
    }

    /// The step the tour is on, kept inside the list's own bounds so a stale index cannot crash it.
    static func step(_ index: Int) -> TourStep {
        let safe = min(max(index, 0), steps.count - 1)
        return steps[safe]
    }

    /// The heading over a step: «جولة سريعة (٢/٥)».
    static func heading(_ index: Int) -> String {
        let safe = min(max(index, 0), steps.count - 1)
        return "جولة سريعة (" + NumberText.plain(Double(safe + 1)) + "/"
            + NumberText.plain(Double(steps.count)) + ")"
    }
}
