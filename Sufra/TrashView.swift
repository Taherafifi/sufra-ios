import SwiftUI

/// السلة: everything deleted is kept for 30 days and can come back. Permanent delete and
/// emptying the bin both ask first.
struct TrashView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirmingEmpty = false

    private struct Item: Identifiable {
        let id: String
        let kind: String
        let label: String
        let at: Double
        let row: [String: Any]
        /// false when the row kept no payload to put back: it is shown so it can be purged, and it
        /// does not offer a restore it cannot carry out
        let canRestore: Bool

        var daysLeft: Int {
            let deleted = Date(timeIntervalSince1970: at / 1000)
            let expiry = deleted.addingTimeInterval(30 * 24 * 3600)
            return max(0, Calendar.current.dateComponents([.day], from: Date(), to: expiry).day ?? 0)
        }
    }

    /// The bin's own rule, the web app's: a deleted line lives thirty days and no more, and the
    /// bin keeps the newest two hundred. The web drops the old ones as it writes; the app reads
    /// the same bin, so it applies the same window on the way out rather than showing a line
    /// that says «باقي ٠ يوم» and can never come back.
    /// A row is past its thirty days only when it says when it went. A row with no deletion time —
    /// written before every entry carried one, or written by a path that forgot it — used to be
    /// filtered out, which deleted it for good without a word (item 45).
    static func kept(_ at: Double?, now: Double = Date().timeIntervalSince1970 * 1000) -> Bool {
        guard let at, at > 0 else { return true }
        return now - at < 30 * 24 * 3600 * 1000
    }

    /// A trash row's own identity. Rows written before every entry carried an id are keyed by
    /// their kind and the instant they were deleted — what they do have — and never by a label,
    /// so restoring or purging one row cannot take every row that shares its name.
    static func key(_ row: [String: Any]) -> String {
        if let id = row["id"] as? String, !id.isEmpty { return id }
        let at = Int((((row["at"] as? Double) ?? 0)).rounded())
        return "t" + String(at) + ":" + ((row["kind"] as? String) ?? "")
    }

    private var items: [Item] {
        let live = model.rows("trash").filter { TrashView.kept($0["at"] as? Double) }
        let newestFirst = Array(live.suffix(200).reversed())
        return newestFirst.enumerated().compactMap { index, row in
            // a row whose payload is not a document is still a row the manager deleted: it is
            // shown so it can be purged on purpose, and it offers no restore it cannot do
            let payload = row["row"] as? [String: Any] ?? [:]
            let kind = (row["kind"] as? String) ?? ""
            let label = (row["label"] as? String)
                ?? (payload["name"] as? String)
                ?? (payload["item"] as? String)
                ?? (payload["title"] as? String)
                ?? "سطر محذوف"
            return Item(id: TrashView.key(row), kind: kind, label: label,
                        at: (row["at"] as? Double) ?? 0, row: payload,
                        canRestore: row["row"] is [String: Any])
        }
    }

    var body: some View {
        ScreenList("trash.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: Item
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection("المحذوفات (\(items.count))") {
                if items.isEmpty {
                    Text("السلة فاضية.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(items) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(item.label).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                Text("باقي \(item.daysLeft) يوم")
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                            }
                            Text(kindLabel(item.kind))
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                            HStack(spacing: 10) {
                                if item.canRestore {
                                    Button("استرجاع") { Task { await restore(item) } }
                                        .accessibilityIdentifier("trash.restore")
                                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                                }
                                Button("حذف نهائي") { Task { await purge(item) } }
                                    .accessibilityIdentifier("trash.purge")
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.red)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                    Button(role: .destructive) {
                        confirmingEmpty = true
                    } label: {
                        Text("تفريغ السلة").font(.system(size: 13, weight: .semibold))
                    }
                    // زرار في آخر الصف: اسمه في التست، وborderless عشان يبقى هو اللي بيدوس
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("trash.empty")
                    .listRowBackground(Theme.card)
                    .confirmationDialog("ده بيمسح كل حاجة في السلة نهائي",
                                        isPresented: $confirmingEmpty, titleVisibility: .visible) {
                        Button("فرّغها", role: .destructive) { Task { await empty() } }
                        Button("إلغاء", role: .cancel) { }
                    }
                }
            }



            KitSection {
                Text("أي حاجة بتتمسح بتفضل هنا 30 يوم وبعدها بتتشال لوحدها.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .navigationTitle("السلة")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func kindLabel(_ kind: String) -> String {
        switch kind {
        case "officer": return "ضابط"
        case "meal": return "وجبة"
        case "buy": return "مشتريات"
        case "spend": return "سداد"
        default: return "سطر"
        }
    }

    private func restore(_ item: Item) async {
        // الخطة بتتبني الأول، والسلة مابتتشالش غير لما نبقى قادرين نرجّع الصف فعلاً: «استرجاع»
        // بيمسح الصف ويكتب في السجل بلا رجوع أسوأ من رفض بالاسم (TRASH-08).
        var restored: [String: [[String: Any]]] = [:]
        switch item.kind {
        case "officer":
            guard var officers = model.writableRows("officers") else { model.refuseRowsWrite(); return }
            officers.append(item.row)
            restored["officers"] = officers
        case "spend":
            guard var spends = model.writableRows("sp") else { model.refuseRowsWrite(); return }
            spends.append(item.row)
            restored["sp"] = spends
        case "meal":
            // وجبة شايلة غاز: الغاز رجع للأنبوبة وقت الحذف، فردّها من هنا بيرجّع الوجبة والغاز
            // مرتين. الطريق الصح ليها «تراجع» (بيرجّع المستند كله زي ما كان)، واللي مش شايلة
            // غاز بترجع من السلة عادي.
            if let cents = item.row["gasCents"] as? Double, cents > 0.5 {
                model.error = "الوجبة دي كان عليها غاز، والغاز رجع للأنبوبة وقت الحذف. رجّعها من «تراجع» عشان الغاز يرجع معاها صح."
                return
            }
            guard var meals = model.writableRows("meals") else { model.refuseRowsWrite(); return }
            meals.append(item.row)
            restored["meals"] = meals
        case "buy":
            guard let buys = model.writableRows("buys") else { model.refuseRowsWrite(); return }
            guard let back = PurchaseTrash.returned(item.row, into: buys) else {
                model.error = PurchaseTrash.refusal(item.row)
                    ?? "صف المشتريات ده مش هينفع يرجّع من السلة."
                return
            }
            restored["buys"] = back
        default:
            break
        }
        guard var trash = model.writableRows("trash") else { model.refuseRowsWrite(); return }
        trash.removeAll { TrashView.key($0) == item.id }
        _ = await model.writeDoc("استرجاع \(item.label) من السلة") { doc in
            doc["trash"] = trash
            for (key, rows) in restored { doc[key] = rows }
        }
    }

    private func purge(_ item: Item) async {
        guard var trash = model.writableRows("trash") else { model.refuseRowsWrite(); return }
        trash.removeAll { TrashView.key($0) == item.id }
        _ = await model.writeDoc("حذف نهائي: \(item.label)") { doc in doc["trash"] = trash }
    }

    private func empty() async {
        _ = await model.writeDoc("تفريغ السلة") { doc in
            doc["trash"] = [[String: Any]]()
        }
    }
}
