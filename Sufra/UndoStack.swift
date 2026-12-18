import Foundation

/// The «تراجع عن آخر عملية» stack: the last few documents, kept inside the
/// document itself under "undo", the same way the web app keeps S.undo.
enum UndoStack {

    static let depth = 5

    /// Snapshots the document as it is now and returns the new document with the
    /// snapshot on top of the stack.
    static func push(_ doc: [String: Any], label: String, at millis: Double) -> [String: Any]? {
        var out = doc
        guard let data = try? JSONSerialization.data(withJSONObject: doc),
              let snapshot = String(data: data, encoding: .utf8)
        else { return nil }
        // a stack with an entry nobody can read is not written over: the snapshot under it would go
        guard var undo = DocRows.writable(doc["undo"]) else { return nil }
        undo.append(["a": label, "t": millis, "st": snapshot])
        if undo.count > depth { undo.removeFirst(undo.count - depth) }
        out["undo"] = undo
        return out
    }

    /// Takes the top snapshot off and returns the document as it was before that
    /// operation, with the shorter stack.
    static func pop(_ doc: [String: Any]) -> (label: String, restored: [String: Any])? {
        guard var undo = DocRows.writable(doc["undo"]) else { return nil }
        guard let last = undo.popLast(),
              let snapshot = last["st"] as? String,
              let data = snapshot.data(using: .utf8),
              let restored = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else { return nil }
        var out = restored
        out["undo"] = undo
        return (label: last["a"] as? String ?? "", restored: out)
    }

    static func labels(_ doc: [String: Any]) -> [String] {
        DocRows.read(doc, "undo").rows.compactMap { $0["a"] as? String }
    }

    static func isEmpty(_ doc: [String: Any]) -> Bool {
        DocRows.read(doc, "undo").rows.isEmpty
    }
}
