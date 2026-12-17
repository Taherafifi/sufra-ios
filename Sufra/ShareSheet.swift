import SwiftUI
import UIKit

/// The system share sheet, with the one thing SwiftUI's ShareLink does not report: whether the
/// share actually finished. إرسال الكشوف unlocks «تم» only on that answer, so a mark means a
/// statement went out and not that a button was pressed.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    let onFinish: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in onFinish(completed) }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// The statement on its way out: the file the sheet takes, keyed by the officer so the row knows
/// whose mark to unlock when the share comes back.
struct ShareTarget: Identifiable {
    let id: String
    let url: URL
}
