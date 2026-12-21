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
                // مسافة جوه الرقم مش رقم (قرار 2): «1 2» تترفض، والطرفين بس اللي بيتقصوا —
                // الخانة بتقصهم قبل ما النص يوصل هنا، فاللي يوصل مسافة في النص يترفض.
                out.append(" ")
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

    /// The same strict scan, with one thing allowed in front: a leading minus.
    ///
    /// A minus is not a different way of writing a figure — `number` refuses it on purpose, because
    /// a box that may hold a price must not quietly accept a negative one. But one screen has its
    /// own sentence for a negative («سعر «أرز» بالسالب»), and it can only say it if it can read the
    /// figure first. This is that reader: the sign is stripped, the rest goes through the same scan,
    /// so «-32» is −32 and «-1,5» is still refused.
    static func signed(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("-") || trimmed.hasPrefix("\u{2212}") {
            let rest = String(trimmed.dropFirst())
            guard let n = number(rest) else { return nil }
            return -n
        }
        return number(trimmed)
    }

    /// The figure, or nil for a box that is blank or not a figure.
    var value: Double? {
        if case .number(let n) = self { return n }
        return nil
    }

    /// True only for a zero that was written: a figure, not an empty box.
    var isWrittenZero: Bool {
        if case .number(let n) = self { return n == 0 }
        return false
    }

    /// What a write needs from the box (item 44). The same text is a figure in one box and a
    /// mistake in another: an empty collection row means «مقبوضش منه حاجة», an empty count in the
    /// stocktake means «العدّ لسه ما اتكتبش».
    enum Need: Equatable {
        /// a figure has to be written; a written zero is a figure (an amount that is zero)
        case figure
        /// an empty box means «nothing to write»; a written zero is a figure
        case optional
        /// a figure has to be written, and a written zero is a mistake, not a count
        case count
        /// the box may be left empty (closing a day without counting), and a written zero is still
        /// a mistake, not a count
        case countOptional
    }

    /// What the box gives a write: the figure, nothing at all, or the sentence that stops it.
    enum Taken: Equatable {
        case value(Double)
        case empty
        case refused(String)

        /// The figure a write stores, or nil when the box was left empty. A refusal is never nil
        /// here: it carries its sentence, and the write stops before it asks for the figure.
        var figure: Double? {
            if case .value(let n) = self { return n }
            return nil
        }

        /// The sentence that stops the write, when there is one.
        var sentence: String? {
            if case .refused(let why) = self { return why }
            return nil
        }
    }

    /// The shape the sentence shows when it teaches: a count is whole, an amount has a point.
    private func shape(_ need: Need) -> String {
        need == .count || need == .countOptional ? "12" : "1234.5"
    }
    /// True where a written zero is a mistake rather than a figure.
    private func zeroIsMistake(_ need: Need) -> Bool { need == .count || need == .countOptional }

    /// The sentence that stops a write, or nil when the box holds what the write needs.
    ///
    /// It names the box, shows the shape, and says why (the officer has to know what to correct):
    /// «المبلغ: «١٢٣٤,٥» مش رقم مفهوم. اكتبه زي ١٢٣٤.٥».
    func refusal(_ label: String, need: Need) -> String? {
        switch self {
        case .number(let n):
            if zeroIsMistake(need), n == 0 {
                return "\(label): الصفر علامة غلط، مش عدّ. اكتب العدّ الحقيقي، زي \(shape(need))"
            }
            return nil
        case .blank:
            if need == .optional || need == .countOptional { return nil }
            return "اكتب \(label) الأول، زي \(shape(need))"
        case .unreadable(let text):
            // السالب رقم مفهوم، بس مش مقبول في الخانة دي. الرفض زي ما هو، والنص بس بيقول السبب
            // بدل ما يقول «مش رقم مفهوم» لرقم مقروء.
            if let signed = NumberField.signed(text), signed < 0 {
                return "\(label): «\(text)» بالسالب. اكتبه بالموجب."
            }
            return "\(label): «\(text)» مش رقم مفهوم. اكتبه زي \(shape(need))"
        }
    }

    /// The sentence to show under the box while the officer is typing: only when something is
    /// written and it is not a figure. An empty box says nothing here, because a screen must not
    /// open scolding; the empty box is answered at the press.
    func typedRefusal(_ label: String, need: Need = .figure) -> String? {
        switch self {
        case .unreadable:
            return refusal(label, need: need)
        case .number(let n) where zeroIsMistake(need) && n == 0:
            // a written zero in a count box is a mistake the officer can see while he types, not
            // only when he presses
            return refusal(label, need: need)
        default:
            return nil
        }
    }

    /// The same, for a box that has to hold a figure and where a written zero is a figure.
    func refusal(_ label: String) -> String? { refusal(label, need: .figure) }

    /// The same, for the old call shape: `zeroIsMistake` is the `count` need.
    func refusal(_ label: String, zeroIsMistake: Bool) -> String? {
        refusal(label, need: zeroIsMistake ? .count : .figure)
    }

    /// The same for a box where a figure bigger than zero is what makes the row a row: an opening
    /// advance of nothing is not an advance. It still names the box and shows the shape.
    func positiveRefusal(_ label: String) -> String? {
        if let why = refusal(label, need: .figure) { return why }
        if case .number(let n) = self, n <= 0 {
            return "\(label): لازم يكون أكبر من صفر، زي \(shape(.figure))"
        }
        return nil
    }

    /// The one call a positive-only write makes.
    func takePositive(_ label: String) -> Taken {
        if let why = positiveRefusal(label) { return .refused(why) }
        if case .number(let n) = self { return .value(n) }
        return .empty
    }

    /// The one call a write makes: hand it the box's label and what the write needs.
    func take(_ label: String, _ need: Need) -> Taken {
        if let why = refusal(label, need: need) { return .refused(why) }
        if case .number(let n) = self { return .value(n) }
        return .empty
    }
}
