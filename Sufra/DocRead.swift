import Foundation

/// Reading the document without losing what it holds (item 77ب).
///
/// A row that is not an object made `as? [[String: Any]] ?? []` fail on the whole array, so the next
/// write put the one row it carried in place of every row that was already there.

/// A named array inside the raw document, read one row at a time.
enum DocRows {
    /// The rows, and how many entries were not rows at all.
    static func read(_ any: Any?) -> (rows: [[String: Any]], rejected: Int) {
        guard let any else { return ([], 0) }
        guard let array = any as? [Any] else { return ([], 1) }
        var rows: [[String: Any]] = []
        var rejected = 0
        for entry in array {
            if let row = entry as? [String: Any] { rows.append(row) } else { rejected += 1 }
        }
        return (rows, rejected)
    }

    static func read(_ doc: [String: Any], _ key: String) -> (rows: [[String: Any]], rejected: Int) {
        read(doc[key])
    }

    /// What a writer may replace. nil when the array holds anything that is not a row: a writer
    /// that cannot read the whole array must not overwrite the part it could not read.
    static func writable(_ any: Any?) -> [[String: Any]]? {
        let read = read(any)
        return read.rejected == 0 ? read.rows : nil
    }

    static func writable(_ doc: [String: Any], _ key: String) -> [[String: Any]]? {
        writable(doc[key])
    }
}
