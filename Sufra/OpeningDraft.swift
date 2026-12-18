import Foundation

/// What he has typed into بداية الحساب and not written yet.
///
/// The screen keeps fourteen fields in `@State`, so walking away from it threw all of them away —
/// the same shape as the plan draft (١٤٣)، والفرق إن الأرقام دي بتتكتب مرة واحدة في أول المدة، فاللي
/// بيضيع فيها بيتكتب تاني بإيده من الذاكرة (١٠٣). It lives on the model, so leaving the screen keeps it.
struct OpeningDraft {
    private var values: [String: String] = [:]

    subscript(key: String) -> String {
        get { values[key] ?? "" }
        set { values[key] = newValue }
    }

    /// True when nothing has been typed, so a screen opening on an empty draft does not overwrite
    /// what it reads from the document.
    var isEmpty: Bool {
        values.values.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    mutating func clear() { values = [:] }
}
