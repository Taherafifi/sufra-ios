import Foundation

/// A row waiting on a decision, held across the moment the alert closes.
///
/// SwiftUI runs an alert button's action and then clears the binding the alert was presented with,
/// so a function that reads that state afterwards reads nil: the button's work runs against nothing
/// and the screen does not change at all (٢٦٠ «فصل» العضو، ٢٦١ «رفض الطلب»). The action therefore
/// takes the row out first, and `take()` is the only way to reach it — the tap cannot be separated
/// from the row it was made on.
struct PendingDecision<Row> {
    private(set) var row: Row?

    var isAsking: Bool { row != nil }

    mutating func ask(_ row: Row) { self.row = row }

    /// The row the button's work runs on. Taking it clears the alert's state in the same breath, so
    /// neither the order of the tap and the dismissal nor a second dismissal can lose it.
    mutating func take() -> Row? {
        defer { row = nil }
        return row
    }

    mutating func cancel() { row = nil }
}
