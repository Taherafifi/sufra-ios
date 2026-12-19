import SwiftUI

/// إرسال الكشوف: one row per officer with his statement to hand over, and the mark the month close
/// reads. The mark is only offered once that officer's statement actually went out from this
/// screen, and the log only records what was sent: the app must not be able to claim a statement
/// was delivered when nothing was shared. There is no «تم لكل الضباط»: a mark for a statement
/// nobody handed over is exactly the false claim the close would then print.
struct StatementsView: View {
    @EnvironmentObject var model: AppModel

    @State private var busy = false
    @State private var files: [String: URL] = [:]
    @State private var note = ""
    /// the officers whose statement went out from this screen while it was open
    @State private var shared: Set<String> = []
    @State private var sharing: ShareTarget?

    private var officers: [Officer] { model.doc.officers }
    private var accounts: Accounts { BalanceEngine.accounts(model.doc) }
    /// The marks that still stand for the officers' figures: a mark whose statement has moved on is
    /// not a statement he has seen, so the row reads unsent and the close's step stays open.
    private var sent: [String: String] { StatementsEngine.current(model.rawDoc, rows: accounts.rows) }
    private var left: [Officer] { StatementsEngine.left(officers: officers, sent: sent) }
    /// One officer's sent stamp, read before the row so its expression keeps a single lookup
    /// (row_check).
    private func stamp(for officer: Officer) -> String? {
        sent[officer.id].map(StatementsEngine.display)
    }
    private var markedCount: Int { max(0, officers.count - left.count) }
    private var doneFraction: Double {
        officers.isEmpty ? 0 : min(1, max(0, Double(markedCount) / Double(officers.count)))
    }
    private var leftWord: String {
        if officers.isEmpty { return "مفيش ضباط." }
        if left.isEmpty { return "كل الكشوف اتبعتت" }
        if left.count == 1 { return "ضابط واحد لسه ما اتبعتش له" }
        return "\(left.count) ضباط لسه ما اتبعتش لهم"
    }

    /// اللوحة: كارت عنابي فيه عدد اللي لسه، وشريط تقدّم «التمت X من N»، وزرار البدء بالترتيب.
    private var statementsHero: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(leftWord)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.onPanel)
            Text("جهّز كشف كل ضابط وشاركه، وبعدها علّم عليه «تم».")
                .font(.system(size: 11))
                .foregroundColor(Theme.onPanel.opacity(0.85))
            ProgressView(value: doneFraction)
                .tint(Theme.gold)
            Text("التمت \(markedCount) من \(officers.count)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.onPanel.opacity(0.9))
            Button("ابدأ الإرسال بالترتيب") { startInOrder() }
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.panel)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Capsule().fill(Theme.onPanel))
                .disabled(busy || left.isEmpty)
            // اللوحة: السطر تحت الزرار، بيقول إن الترتيب واحد واحد والكشف بيتشارك لوحده
            Text("هتمشي عليهم واحد واحد، وكل كشف هيتشارك لوحده")
                .font(.system(size: 10.5))
                .foregroundColor(Theme.onPanel.opacity(0.8))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.panel))
    }

    /// «ابدأ الإرسال بالترتيب»: the first officer still unsent, prepared and handed to the share
    /// sheet — the same two steps his row does, in the order the list is in. It marks nobody: the
    /// mark still comes from the row, after the share really went out.
    private func startInOrder() {
        guard let next = officers.first(where: { sent[$0.id] == nil }) else {
            note = "كل الكشوف اتبعتت."
            return
        }
        makeFile(next)
        share(next)
    }

    var body: some View {
        ScreenList("statements.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: StatementsView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection {
                statementsHero
                    .listRowBackground(Color.clear)
            }


            KitSection {
                Text("جهّز الكشف، شاركه من هنا، وبعدها «تم». العلامة دي اللي قفل الشهر بيقراها، فمفيش علامة من غير مشاركة.")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection("الضباط") {
                ForEach(officers) { officer in
                    StatementOfficerRow(name: officer.name,
                                        phone: officer.ph,
                                        hasFile: files[officer.id] != nil,
                                        stamp: stamp(for: officer),
                                        canMark: shared.contains(officer.id),
                                        busy: busy,
                                        onPrepare: { makeFile(officer) },
                                        onShare: { share(officer) },
                                        onMark: { Task { await mark(officer) } },
                                        onUnmark: { Task { await unmark(officer) } })
                    .listRowBackground(Theme.card)
                }
            }


            if !note.isEmpty {
                KitSection {
                    Text(note).font(.system(size: 12)).foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                }

            }

        }
        .navigationTitle("إرسال الكشوف")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sharing) { target in
            ShareSheet(items: [target.url]) { completed in
                sharing = nil
                if completed { shared.insert(target.id) }
            }
        }
    }

    private func makeFile(_ officer: Officer) {
        guard let row = accounts.rows.first(where: { $0.officerID == officer.id }) else { return }
        let data = StatementDocument.pdf(doc: model.doc, row: row, name: row.name,
                                         meta: .init(issuer: model.member?.displayName ?? "",
                                                     issued: StatementDocument.stamp()))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(StatementsEngine.fileName(name: row.name, officerID: officer.id))
        do {
            try data.write(to: url, options: .atomic)
            files[officer.id] = url
        } catch {
            note = "الكشف ما اتجهزش على الموبايل."
        }
    }

    private func share(_ officer: Officer) {
        guard let url = files[officer.id] else { return }
        sharing = ShareTarget(id: officer.id, url: url)
    }

    private func mark(_ officer: Officer) async {
        busy = true
        defer { busy = false }
        let stamp = StatementsEngine.stamp(Date())
        // the mark carries the figures it was built on, so a later movement in his account shows
        // the statement as unsent instead of leaving a green mark on a paper that changed
        let row = accounts.rows.first { $0.officerID == officer.id }
        let mark = StatementsEngine.mark(stamp: stamp,
                                         fingerprint: row.map(StatementsEngine.fingerprint) ?? "")
        let ok = await model.writeDoc("إرسال كشف " + officer.name) { doc in
            let next = StatementsEngine.marked(doc, officerID: officer.id, stamp: mark)
            doc["sent"] = next["sent"] ?? doc["sent"] ?? [:]
        }
        // a mark that did not reach the document leaves the row saying «لسه», which reads as a
        // press that did nothing. Say it out loud instead.
        if !ok { note = "العلامة ما اتسجلتش — السطر هيفضل «لسه» لحد ما الحفظ ينجح." }
    }

    private func unmark(_ officer: Officer) async {
        busy = true
        defer { busy = false }
        _ = await model.writeDoc("إرجاع علامة إرسال كشف " + officer.name) { doc in
            let next = StatementsEngine.cleared(doc, officerID: officer.id)
            doc["sent"] = next["sent"] ?? doc["sent"] ?? [:]
        }
    }
}

/// One officer on the statements screen: his name, the number the statement goes to, the mark, and
/// the two steps that earn it — prepare the file, share it, and only then «تم».
struct StatementOfficerRow: View {
    let name: String
    let phone: String
    let hasFile: Bool
    let stamp: String?
    let canMark: Bool
    let busy: Bool
    let onPrepare: () -> Void
    let onShare: () -> Void
    let onMark: () -> Void
    let onUnmark: () -> Void

    private var marked: Bool { stamp != nil }
    private var phoneLine: String { phone.isEmpty ? "مفيش رقم" : phone }
    private var phoneTint: Color { phone.isEmpty ? Theme.red : Theme.muted }

    /// One row, one state. Before this the row could offer a green «تم» beside the word «لسه»,
    /// which reads as the screen contradicting itself: a statement that has been shared is not
    /// «لسه», it is waiting for its mark.
    /// اللوحة: بادج حالة لكل ضابط، «ما اتبعتلوش» أو «اتبعت»، وزرار «جهّز الكشف» عنابي.
    private var badgeText: String {
        if marked { return "اتبعت" }
        if canMark { return "اتشارك — محتاج تسجيل" }
        return "ما اتبعتلوش"
    }

    private var badgeTint: Color {
        if marked { return Theme.green }
        if canMark { return Theme.gold }
        return Theme.muted
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            // اللوحة: دايرة بأول حرف من اسمه، فالاسم بيتعرف من بعيد قبل ما يتقرا
            ZStack {
                Circle().fill(Theme.sand).frame(width: 34, height: 34)
                Text(String(name.prefix(1)))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Theme.terra)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text(phoneLine)
                    .font(.system(size: 11))
                    .foregroundColor(phoneTint)
                    .environment(\.layoutDirection, .leftToRight)
                if let stamp {
                    Text("اتسجل " + stamp)
                        .font(.system(size: 10)).foregroundColor(Theme.muted)
                        .environment(\.layoutDirection, .leftToRight)
                }
            }
            Spacer(minLength: 6)
            // اللوحة: البادج والزرار جنب الاسم على نفس البلوك، مش الزرار تحت الاسم بسطر لوحده
            VStack(alignment: .trailing, spacing: 6) {
                Chip(badgeText, tint: badgeTint)
                HStack(spacing: 8) {
                    Button(hasFile ? "شارك الكشف" : "جهّز الكشف",
                           action: hasFile ? onShare : onPrepare)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.onAction)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(Theme.action))
                    // «تم» is only offered while the mark is still missing: a marked row that also
                    // showed a «تم» button offered to do what had already been done
                    if canMark && !marked {
                        Button("تم", action: onMark)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.green)
                    }
                    if marked {
                        Button("ارجّع العلامة", action: onUnmark)
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                    }
                }
                .disabled(busy)
            }
        }
    }
}
