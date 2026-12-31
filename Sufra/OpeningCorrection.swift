import Foundation

/// D4: تصحيح رصيد افتتاحي.
///
/// The three opening figures lock the moment the books open, and they used to have no way back: a
/// figure typed wrong stayed wrong for the life of the battalion, and the only sentence the screen
/// offered was «بتتعدل بتسوية» with nothing to press. The correction here is that settlement: the
/// figure moves to what it should have been, the old one stays in السجل, and no other account is
/// touched.
enum OpeningCorrection {

    /// The screen's words under the keys it asks for. A key never reaches the screen: the field is
    /// named the way the box is named, and the log line carries that name, not `books.cash`.
    static let keys: [String: String] = [
        "books.correctButton": "صحّح الأرصدة الافتتاحية",
        "books.correctTitle": "تصحيح رصيد افتتاحي",
        "books.correctBody": "التصحيح بيتكتب في السجل كتسوية. الرصيد القديم هيفضل باين، ومش بيتغيّر أي حساب تاني.",
        "books.correctConfirm": "صحّح",
        "books.correctCancel": "إلغاء",
        "books.correctLine": "{الخانة}: من {القديم} لـ{الجديد} — الفرق {الفرق}",
        "log.openingCorrection": "تصحيح افتتاحي — {الخانة}: من {القديم} لـ{الجديد}، الفرق {الفرق}"
    ]

    /// A key with no words behind it answers an empty string rather than the key: a missing sentence
    /// is a gap on the screen, not `books.correctButton` printed at a man.
    static func text(_ key: String) -> String { keys[key] ?? "" }

    /// The one figure a correction is about.
    enum Field: String, CaseIterable, Identifiable {
        case cash = "books.cash"
        case stock = "books.stock"
        case gas = "books.gas"

        var id: String { rawValue }

        /// The name the box carries on «بداية الحساب».
        var label: String {
            switch self {
            case .cash: return "كاش في الخزنة دلوقتي"
            case .stock: return "بضاعة في المخزن"
            case .gas: return "غاز في الأنبوبة"
            }
        }

        /// The key under `books` that holds the figure.
        var bookKey: String {
            switch self {
            case .cash: return "cash"
            case .stock: return "stock"
            case .gas: return "gas"
            }
        }
    }

    private static func rd(_ v: Double) -> Double { (v * 100).rounded() / 100 }

    /// المفتاح الافتتاحي على السيرفر اللي بيتغيّر مع الخانة دي.
    ///
    /// الكاش هو الوحيد اللي ليه مفتاح افتتاحي مباشر (`cash0`)؛ المخزن والغاز بيتكتبوا في `books`
    /// وبس، والسيرفر ما بيحرسهمش. يعني تصحيح الكاش بيمشي من `correct_opening_balance` بعد القفل،
    /// وتصحيح المخزن/الغاز بيفضل حفظ عادي.
    static func serverOpeningKey(_ field: Field) -> String? {
        field == .cash ? "cash0" : nil
    }

    /// أقل طول للسبب اللي السيرفر بيقبله (`reason_required` تحته).
    static let reasonMinimum = 10

    /// The difference with its sign: «+600», «−150», and «0» when nothing moved.
    static func signed(_ diff: Double) -> String {
        let d = rd(diff)
        if abs(d) < 0.005 { return "0" }
        return (d > 0 ? "+" : "−") + NumberText.plain(abs(d))
    }

    /// A template with its placeholders filled: the sentence is written once, under its key, and
    /// every screen reads the same one.
    static func filled(_ key: String, _ field: Field, from: Double, to: Double) -> String {
        text(key)
            .replacingOccurrences(of: "{الخانة}", with: field.label)
            .replacingOccurrences(of: "{القديم}", with: NumberText.plain(from))
            .replacingOccurrences(of: "{الجديد}", with: NumberText.plain(to))
            .replacingOccurrences(of: "{الفرق}", with: signed(to - from))
    }

    /// «{الخانة}: من {القديم} لـ{الجديد} — الفرق {الفرق}», what the sheet shows before the press.
    static func line(_ field: Field, from: Double, to: Double) -> String {
        filled("books.correctLine", field, from: from, to: to)
    }

    /// «تصحيح افتتاحي — {الخانة}: من {القديم} لـ{الجديد}، الفرق {الفرق}», the one line السجل gets.
    static func logLine(_ field: Field, from: Double, to: Double) -> String {
        filled("log.openingCorrection", field, from: from, to: to)
    }

    /// The figure the books hold for a field right now.
    static func current(_ doc: [String: Any], _ field: Field) -> Double {
        let books = doc["books"] as? [String: Any] ?? [:]
        return rd(BooksEngine.money(books[field.bookKey]))
    }

    /// Nil when there is nothing to correct: the same figure is not a settlement, and a press that
    /// writes nothing is a button that lies about what it did.
    ///
    /// The drawer the cash book starts from (`cash0`) moves with a corrected cash figure: it is the
    /// same account being corrected, not another one, and a figure that stayed out of `cash0` would
    /// sit on the screen and in no total. Every other figure is left exactly as it was.
    /// `moveDrawer: false` لما السيرفر كتب `cash0` بنفسه في `correct_opening_balance`: الحركة دي
    /// بتتكتب مرة واحدة، والسطر اللي هنا بيكمّل `books` والسجل بس.
    static func corrected(_ doc: [String: Any], field: Field, to: Double,
                          at: Double, moveDrawer: Bool = true) -> [String: Any]? {
        let from = current(doc, field)
        let diff = rd(to - from)
        guard abs(diff) >= 0.005 else { return nil }
        var out = doc
        var books = out["books"] as? [String: Any] ?? [:]
        books[field.bookKey] = rd(to)
        books["correctedAt"] = at
        out["books"] = books
        if field == .cash && moveDrawer {
            out["cash0"] = rd(BooksEngine.money(out["cash0"]) + diff)
        }
        return out
    }
}

