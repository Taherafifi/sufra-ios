import Foundation

/// The الجدول screen's typed-but-unsaved plan lines, and what saving one would replace.
///
/// It lives on the model, not on the screen, for one reason: a line typed into a slot used to be
/// `@State`, so leaving the screen threw it away without a word (١٤٣). The second thing it answers is
/// whether a save would write over a plan that was already there, so the screen can ask before
/// replacing something he wrote by hand (١٤٢).
struct PlanDraft {
    private(set) var texts: [String: String] = [:]

    /// What the field shows: what he typed, or the plan already written for that slot.
    func text(for key: String, saved: String) -> String {
        texts[key] ?? saved
    }

    mutating func set(_ text: String, for key: String) { texts[key] = text }

    mutating func clear(_ key: String) { texts[key] = nil }

    /// The plan already written for this slot when saving `text` would replace it, or nil when there
    /// is nothing to replace: nothing saved before, nothing typed, or the same words.
    func replaced(key: String, saved: String, with text: String) -> String? {
        let old = saved.trimmingCharacters(in: .whitespacesAndNewlines)
        let new = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !old.isEmpty, !new.isEmpty, old != new else { return nil }
        return old
    }
}
