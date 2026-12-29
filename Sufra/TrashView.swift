import SwiftUI

/// السلة: everything deleted is kept for 30 days and can come back. Permanent delete and
/// emptying the bin both ask first.
struct TrashView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirmingEmpty = false
    /// الصف اللي بيتسأل عن مسحه النهائي. المسح النهائي بيسأل الأول، والسؤال بيسمّي اللي وراه
    /// والمبلغ (بند ٧٨) — «متأكد؟» لوحدها مش تأكيد.
    @State private var confirmingPurge: Item?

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
    static func key(_ row: [String: Any]) -> String { TrashRestore.key(row) }

    /// الصفوف اللي بتتعرض في السلة: اللي جوّا النافذة، الأحدث ٢٠٠، الأحدث الأول.
    /// صف ناقص حقل (مالوش وقت حذف، ولا نسخة محفوظة) **بيتعرض برضه**: حجبه من الشاشة كان مسح
    /// نهائي بصمت للمكان الوحيد اللي المفروض الغلط يرجع منه (بند ٤٥). اللي مالوش نسخة بيتعرض
    /// بزرار «حذف نهائي» بس، من غير «استرجاع».
    static func shown(_ rows: [[String: Any]],
                      now: Double = Date().timeIntervalSince1970 * 1000) -> [[String: Any]] {
        let live = rows.filter { TrashView.kept($0["at"] as? Double, now: now) }
        return Array(live.suffix(200).reversed())
    }

    private var items: [Item] {
        let newestFirst = TrashView.shown(model.rows("trash"))
        return newestFirst.compactMap { row in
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
                                // borderless: زرار افتراضي جوّه صف List مابيشغّلش عمله — اللمسة
                                // بتروح على الصف، و«حذف نهائي» كان بيبان ويتلمس ومابيسألش (#430).
                                if item.canRestore {
                                    Button("استرجاع") { Task { await restore(item) } }
                                        .buttonStyle(.borderless)
                                        .accessibilityIdentifier("trash.restore")
                                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                                }
                                Button("حذف نهائي") { confirmingPurge = item }
                                    .buttonStyle(.borderless)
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
                    // سؤال «حذف نهائي» لصف واحد: عنوانه بيسمّي الصف، ونصه بيسمّي اللي وراه
                    // والمبلغ. المعرّف على زرار التنبيه لأن «حذف نهائي» موجود مرتين.
                    .confirmationDialog(purgeTitle, isPresented: Binding(
                        get: { confirmingPurge != nil },
                        set: { if !$0 { confirmingPurge = nil } }
                    ), titleVisibility: .visible) {
                        Button("احذف نهائي", role: .destructive) {
                            let item = confirmingPurge
                            confirmingPurge = nil
                            if let item { Task { await purge(item) } }
                        }
                        .accessibilityIdentifier("trash.purgeConfirm")
                        Button("إلغاء", role: .cancel) { confirmingPurge = nil }
                    } message: {
                        Text(purgeAsk)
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
        case "issue": return "صرف"
        default: return "سطر"
        }
    }

    private func restore(_ item: Item) async {
        // كل الأنواع بترجع من محرّك واحد قابل للاختبار (`TrashRestore`): صف السلة بيستهلك مرة
        // واحدة، الغاز بيرجع مع وجبته، ووجبة الشهر المقفول بتترفض بالاسم قبل أي كتابة.
        // والنوع اللي التطبيق ما يعرفهوش بيترفض **قبل** أي مسح — الصف ما بيتشالش عشان ما يضيعش
        // (المخالفة #xspykq: صف الديمو نوعه sp والحقيقي spend).
        switch TrashRestore.restore(model.rawDoc, key: item.id) {
        case .refused(let why):
            model.error = why
        case .unreadable:
            model.refuseRowsWrite()
        case .restored(let doc, let log):
            _ = await model.writeDoc(log) { current in current = doc }
        }
    }

    private var purgeTitle: String {
        guard let item = confirmingPurge else { return "" }
        return "احذف «" + item.label + "» نهائي؟"
    }

    /// اللي وراه والمبلغ من الصف نفسه، ومن غير اختراع: صف مالوش مورد أو مبلغ بيتسأل من غيرهم.
    private var purgeAsk: String {
        guard let item = confirmingPurge else { return "" }
        let who = ((item.row["who"] as? String) ?? "").trimmingCharacters(in: .whitespaces)
        let amount = (item.row["total"] as? Double) ?? (item.row["a"] as? Double) ?? 0
        var parts: [String] = []
        if !who.isEmpty { parts.append(who) }
        if amount > 0 { parts.append(Theme.number(amount) + " جنيه") }
        let detail = parts.isEmpty ? "" : parts.joined(separator: " · ") + ". "
        return detail + "المسح نهائي، والصف مش هيرجع تاني، والاسترجاع بيتشال معاه."
    }

    private func purge(_ item: Item) async {
        if let why = TrashRestore.purgeProblem(model.rawDoc, key: item.id) {
            model.error = why
            return
        }
        guard var trash = model.writableRows("trash") else { model.refuseRowsWrite(); return }
        trash.removeAll { TrashView.key($0) == item.id }
        _ = await model.writeDoc("حذف نهائي: \(item.label)") { doc in doc["trash"] = trash }
    }

    private func empty() async {
        // سلة فاضية: مفيش كتابة ومفيش سطر وهمي في السجل
        guard !TrashRestore.isEmpty(model.rawDoc) else { return }
        _ = await model.writeDoc("تفريغ السلة") { doc in
            doc["trash"] = [[String: Any]]()
        }
    }
}
