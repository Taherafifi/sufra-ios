import Foundation

/// رصيد البداية: the figures a battalion starts from. One place reads them, so a field that holds
/// nothing, or holds words, is refused instead of being written as zero.
enum OpeningEngine {

    struct Figure {
        /// the number the field holds, or nil when it does not hold one
        let value: Double?
        /// why it is not a number, in words the screen can show
        let problem: String?
    }

    /// The opening cash as the field holds it. Blank is not zero: a zero written over the opening
    /// cash empties the drawer on every screen that reads it, and nothing says it happened.
    static func cash(text: String) -> Figure {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else {
            return Figure(value: nil, problem: "اكتب رصيد الكاش، أو اكتب ٠ لو الخزنة فاضية.")
        }
        guard let value = number(t) else {
            return Figure(value: nil, problem: "«" + t + "» مش رقم. اكتب رصيد الكاش بالأرقام.")
        }
        return Figure(value: value, problem: nil)
    }

    /// Arabic-Indic digits, the Arabic decimal separator and the Arabic thousands separator are what
    /// the phone's own keyboard writes, so they read here too. Anything else is not a number.
    static func number(_ text: String) -> Double? {
        var out = ""
        for ch in text {
            if ch.isNumber, let digit = ch.wholeNumberValue {
                out.append(String(digit))
            } else if ch == "," || ch == "٬" || ch == " " || ch == "\u{00A0}" {
                continue
            } else if ch == "." || ch == "٫" {
                if out.contains(".") { return nil }
                out.append(".")
            } else {
                return nil
            }
        }
        guard !out.isEmpty, out != "." else { return nil }
        return Double(out)
    }
}
