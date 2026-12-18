import Foundation

extension AppModel {

    /// The fixes المراقبة can carry out right now, keyed by finding id.
    var monitorPlans: [String: MonitorPlan] { MonitorEngine.plans(doc) }

    /// True when there is an operation the manager can still take back.
    var canUndo: Bool { !UndoStack.isEmpty(rawDoc) }

    var lastUndoLabel: String { UndoStack.labels(rawDoc).last ?? "" }

    /// Runs a fix the manager approved. The document is snapshotted first, so it
    /// can be undone, and the change is written to السجل.
    func applyPlan(_ plan: MonitorPlan) async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        guard var docJSON = UndoStack.push(rawDoc, label: plan.logLine,
                                           at: Date().timeIntervalSince1970 * 1000) else {
            refuseRowsWrite()
            return
        }
        plan.apply(&docJSON)
        appendLog(&docJSON, plan.logLine)
        await push(docJSON, expectedVersion: version)
    }

    /// Takes back the last operation, the way the web app's «تراجع عن آخر عملية» does.
    func undoLast() async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        guard let popped = UndoStack.pop(rawDoc) else {
            error = "مفيش عملية تتراجع."
            return
        }
        var target = popped.restored
        appendLog(&target, "تراجع عن: " + popped.label)
        await push(target, expectedVersion: version)
    }
}
