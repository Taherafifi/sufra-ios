import Foundation

/// What a save from الإعدادات would write, and what it has to refuse or ask about first.
///
/// The screen fills its fields when it opens and used to write all of them back on save. Two things
/// went wrong with that: a figure somebody else changed in the meantime was quietly put back to the
/// stale number, and a field that is not a number was written as zero (٥٧). A save now writes only
/// the fields he actually changed, refuses a number it cannot read, and names a field that changed
/// somewhere else before writing over it.
struct SettingsEdit {

    /// One field on the screen: the document key it writes, its Arabic label, whether it has to be a
    /// number, the text it held when the screen opened, and the text in it now.
    struct Field {
        let key: String
        let label: String
        let numeric: Bool
        let loaded: String
        let typed: String
    }

    let fields: [Field]
    /// what the document holds right now, in the same text the fields take
    let current: [String: String]

    /// The fields he changed. A field left alone is never written, and that alone is what stops a
    /// save from putting back a value somebody else changed.
    var changed: [Field] {
        fields.filter { clean($0.typed) != clean($0.loaded) }
    }

    /// Fields whose typed text is not a number the document can hold.
    var invalid: [Field] {
        changed.filter { $0.numeric && !SettingsEdit.isNumber($0.typed) }
    }

    /// Fields he changed that also changed somewhere else since the screen opened: writing them
    /// would overwrite the other person's value.
    var conflicts: [Field] {
        changed.filter { clean(current[$0.key] ?? "") != clean($0.loaded) }
    }

    var hasWork: Bool { !changed.isEmpty }

    /// The fields that may be written right now: changed, readable, and not in conflict.
    var writable: [Field] {
        let bad = Set(invalid.map { $0.key })
        let clash = Set(conflicts.map { $0.key })
        return changed.filter { !bad.contains($0.key) && !clash.contains($0.key) }
    }

    static func isNumber(_ text: String) -> Bool {
        let cleaned = text.replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "\u{066C}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let value = Double(cleaned) else { return false }
        return value >= 0
    }

    private func clean(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
