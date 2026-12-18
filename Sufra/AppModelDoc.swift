import Foundation

extension AppModel {

    /// One way to change the battalion document: mutate the raw JSON, leave a line in the
    /// log, push it with the version we hold. Every screen that writes goes through here so
    /// no write can quietly skip the log or the version check.
    func writeDoc(_ log: String, _ mutate: (inout [String: Any]) -> Void) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        var docJSON = rawDoc
        mutate(&docJSON)
        if !log.isEmpty { appendLog(&docJSON, log) }
        // كل كتابة بتنضّف المستند من الصفوف اللي نافذتها خلصت: الشاشات بتحجبها عن العرض،
        // لكن المستند كان بيفضل شايلها للأبد.
        docJSON = DocPrune.applied(docJSON, now: Date().timeIntervalSince1970 * 1000)
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Opens the last closed month again: the document goes back to what it was before the close,
    /// period, meals, payments, counts and carried figures included. The closed state is
    /// snapshotted first, so the reopen can itself be taken back with «تراجع عن آخر عملية».
    /// Returns nil on success, or the reason it refused.
    func reopenClosedMonth() async -> String? {
        guard session != nil, !battalionID.isEmpty else { return "مش متصل بالكتيبة." }
        if let problem = MonthCloseEngine.reopenProblem(rawDoc) { return problem }
        guard let restored = MonthCloseEngine.reopened(rawDoc) else {
            return "النسخة المحفوظة مش مقروءة، فمش هقدر أرجّع الشهر."
        }
        let label = MonthCloseEngine.closedMonth(rawDoc)?.label ?? "شهر مقفول"
        let snapshotted = UndoStack.push(rawDoc, label: "فتح " + label,
                                         at: Date().timeIntervalSince1970 * 1000)
        var docJSON = restored
        docJSON["undo"] = snapshotted["undo"]
        appendLog(&docJSON, "فتح الشهر المقفول وترجيع الأرصدة")
        await push(docJSON, expectedVersion: version)
        return error
    }

    /// Reads and writes a named array inside the document, which is how most of the small
    /// screens keep their rows.
    ///
    /// The array is read row by row before it is written back. One entry that was not a row used
    /// to fail the whole cast, so this write put its one row in place of every row already there
    /// (item 77ب).
    func appendRow(_ key: String, row: [String: Any], log: String) async -> Bool {
        guard var rows = DocRows.writable(rawDoc, key) else { return refuseRowsWrite() }
        rows.append(row)
        return await writeDoc(log) { doc in doc[key] = rows }
    }

    func removeRow(_ key: String, where match: (([String: Any]) -> Bool), log: String) async -> Bool {
        guard var rows = DocRows.writable(rawDoc, key) else { return refuseRowsWrite() }
        rows.removeAll(where: match)
        return await writeDoc(log) { doc in doc[key] = rows }
    }

    /// The rows a screen may rewrite. nil when the array holds an entry that is not a row.
    func writableRows(_ key: String) -> [[String: Any]]? { DocRows.writable(rawDoc, key) }

    /// Says why a write did not happen, in a sentence, and answers false for the caller to return.
    @discardableResult
    func refuseRowsWrite() -> Bool {
        error = "القايمة فيها سطر مش مقروء، فمش هكتب فوقها. شوف السطر الغريب الأول."
        return false
    }

    /// The rows of a named array, newest last.
    func rows(_ key: String) -> [[String: Any]] {
        DocRows.read(rawDoc, key).rows
    }
}
