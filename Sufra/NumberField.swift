import Foundation

/// What a box the manager typed into actually holds (items 44، 115، 264).
///
/// `parseNumber` answers a figure for any text at all, and its answer for «مفيش» is zero: the
/// figure is then written to the document and the month is closed on it. This keeps the three
/// states a box can be left in apart — a figure, an empty box, and something that is not a
/// figure — and gives each one its own sentence, so a write can refuse instead of inventing a
/// zero. A written zero is a figure: whether zero is allowed is the box's policy, not the reader's.
///
/// There is one folding rule and one strict scan here, and they are the rule `OpeningEngine.number`
/// already carried: the app is unifying its readers, not adding a third (items 44، 264).
enum NumberField: Equatable {
    /// a figure was written, a written zero included
    case number(Double)
    /// nothing was written: an empty box, or spaces
    case blank
    /// something was written and it is not a figure; the text as typed, trimmed
    case unreadable(String)

    /// The reader. The one place a box becomes a figure.
    static func read(_ text: String) -> NumberField {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .blank }
        guard let n = number(trimmed) else { return .unreadable(trimmed) }
        return .number(n)
    }

    static func read(_ text: String?) -> NumberField {
        guard let text else { return .blank }
        return read(text)
    }

    /// The one folding rule (item 115): every digit the phone's keyboard writes — Arabic-Indic,
    /// Persian, and any other Unicode digit — becomes ASCII, the Arabic decimal separator becomes a
    /// point, and the spaces are dropped. Nothing is invented here: letters pass through as they
    /// are, for `number` to refuse.
    ///
    /// `keepGrouping` keeps the thousands marks in place, for the strict scan that has to check
    /// where they sit. The display path drops them, which is what `parseNumber` has always done.
    static func folded(_ text: String, keepGrouping: Bool = false) -> String {
        var out = ""
        for ch in text {
            if ch.isNumber, let digit = ch.wholeNumberValue {
                out.append(String(digit))
            } else if ch == " " || ch == "\u{00A0}" {
                continue
            } else if ch == "\u{066B}" {                       // ٫ the Arabic decimal separator
                out.append(".")
            } else if ch == "," || ch == "\u{066C}" {          // , and ٬ the thousands marks
                if keepGrouping { out.append(",") }
                continue
            } else {
                out.append(ch)
            }
        }
        return out
    }

    /// The figure the box holds, or nil when what is written is not one figure.
    ///
    /// This is `OpeningEngine.number`'s rule, moved into the one reader (items 44، 264): after
    /// folding, only digits, at most one point, and thousands marks where they belong are a figure.
    /// A letter, a second point or a sign is not, and it is refused rather than read as zero.
    ///
    /// A comma is a thousands mark only when exactly three digits follow it and then a separator or
    /// the end of the text. `1.234,5` is the European order — a different figure — so it is refused
    /// and never guessed into either 1234.5 or 1.2345.
    static func number(_ text: String) -> Double? {
        let chars = Array(folded(text.trimmingCharacters(in: .whitespacesAndNewlines),
                                 keepGrouping: true))
        var out = ""
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if ch.isNumber {
                out.append(ch)
                i += 1
            } else if ch == "." {
                if out.contains(".") { return nil }
                out.append(".")
                i += 1
            } else if ch == "," {
                let group = Array(chars[(i + 1)...].prefix(3))
                let after: Character? = i + 4 < chars.count ? chars[i + 4] : nil
                guard group.count == 3, group.allSatisfy({ $0.isNumber }),
                      after == nil || after == "," || after == "." else { return nil }
                i += 1
            } else {
                return nil
            }
        }
        guard !out.isEmpty, out != "." else { return nil }
        return Double(out)
    }

    /// The figure, or nil for a box that is blank or not a figure.
    var value: Double? {
        if case .number(let n) = self { return n }
        return nil
    }

    /// True only for a zero that was written: a figure, and a mistake in the boxes that cannot be zero.
    var isWrittenZero: Bool {
        if case .number(let n) = self { return n == 0 }
        return false
    }

    /// The sentence that stops a write, or nil when the box holds a figure.
    func refusal(_ label: String) -> String? {
        refusal(label, zeroIsMistake: false)
    }

    /// The same, for a box where a written zero is a mistake rather than a count.
    func refusal(_ label: String, zeroIsMistake: Bool) -> String? {
        switch self {
        case .number(let n):
            if zeroIsMistake, n == 0 {
                return "الصفر في \(label) علامة غلط، مش عدّ. اكتب العدّ الحقيقي."
            }
            return nil
        case .blank:
            return "اكتب \(label) الأول."
        case .unreadable(let text):
            return "«\(text)» مش رقم. اكتب رقم، أو سيب الخانة فاضية."
        }
    }
}
