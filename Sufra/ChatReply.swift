import Foundation

/// One run of a chat line: either the words as they were written, or the id of the meal the line
/// names. «مرجع الوجبة:» stays with the words, so the line still reads as he wrote it, and the id
/// becomes a chip that opens the meal.
enum ChatSegment: Equatable {
    case text(String)
    case meal(String)
}

extension ChatEngine {

    // MARK: - answering one line

    /// The line above the composer while he answers one message: its first 80 characters on one
    /// line, the way the web app shows it.
    static func replyPreview(_ body: String) -> String {
        let flat = flatten(body)
        return flat.count <= 80 ? flat : String(flat.prefix(80))
    }

    /// The quoted block above a reply: the first 70 characters of the line being answered, or
    /// «اتحذفت» when it was deleted. A parent that is not in the loaded window is named as not
    /// loaded rather than passed off as the message itself.
    static func quotedText(_ parent: ChatMessage?) -> String {
        guard let parent else { return "الرسالة الأصلية مش محمّلة" }
        if parent.deleted { return "اتحذفت" }
        let flat = flatten(parent.body)
        return flat.count <= 70 ? flat : String(flat.prefix(70))
    }

    private static func flatten(_ body: String) -> String {
        body.replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    // MARK: - a meal named in a line

    /// Splits a line where it names a meal, so the id can be a chip. Everything else is left
    /// exactly as it was written, newlines included.
    static func segments(_ body: String) -> [ChatSegment] {
        let pattern = "مرجع الوجبة:[ \\t]*([A-Za-z0-9_-]+)"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [.text(body)] }
        let ns = body as NSString
        var out: [ChatSegment] = []
        var cursor = 0
        for match in regex.matches(in: body, range: NSRange(location: 0, length: ns.length)) {
            let idRange = match.range(at: 1)
            if idRange.location == NSNotFound { continue }
            if idRange.location > cursor {
                out.append(.text(ns.substring(with: NSRange(location: cursor,
                                                             length: idRange.location - cursor))))
            }
            out.append(.meal(ns.substring(with: idRange)))
            cursor = match.range.location + match.range.length
        }
        if cursor < ns.length {
            out.append(.text(ns.substring(with: NSRange(location: cursor,
                                                         length: ns.length - cursor))))
        }
        return out.isEmpty ? [.text(body)] : out
    }

    // MARK: - filing a complaint

    /// The reference a complaint is filed under: «WC-» and six characters from the seed, so the
    /// same seed always files under the same reference and a test can pin it.
    static func newComplaintRef(_ seed: String) -> String {
        let cleaned = seed.uppercased().filter { $0.isLetter || $0.isNumber }
        let tail = String(cleaned.suffix(6))
        return "WC-" + (tail.isEmpty ? "000000" : tail)
    }

    /// The line a complaint is filed with, in the same words the web app writes, so a complaint
    /// filed on the phone reads the same in both clients and `parsed` reads it back.
    static func complaintBody(name: String, what: String, date: String, mealID: String,
                              ref: String, note: String) -> String {
        var text = "السلام عليكم، أنا \(name). في حاجة غلط في \(what) يوم \(date)."
        if !mealID.isEmpty {
            text += "\nمرجع الوجبة: " + mealID
        }
        text += "\nمرجع الشكوى: " + ref
        text += "\n\nكلامي:\n" + note
        return text
    }
}
