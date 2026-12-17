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
    private var sent: [String: String] { StatementsEngine.sent(model.rawDoc) }
    private var left: [Officer] { StatementsEngine.left(officers: officers, sent: sent) }

    var body: some View {
        ScreenList("statements.root") {
            Section {
                Text(StatementsEngine.headline(officers: officers, sent: sent))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(left.isEmpty ? Theme.green : Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("الكشوف")
            } footer: {
                Text("جهّز الكشف، شاركه من هنا، وبعدها «تم». العلامة دي اللي قفل الشهر بيقراها، فمفيش علامة من غير مشاركة.")
            }

            Section {
                ForEach(officers) { officer in
                    StatementOfficerRow(name: officer.name,
                                        phone: officer.ph,
                                        hasFile: files[officer.id] != nil,
                                        stamp: sent[officer.id],
                                        canMark: shared.contains(officer.id),
                                        busy: busy,
                                        onPrepare: { makeFile(officer) },
                                        onShare: { share(officer) },
                                        onMark: { Task { await mark(officer) } },
                                        onUnmark: { Task { await unmark(officer) } })
                    .listRowBackground(Theme.card)
                }
            } header: {
                Text("الضباط")
            }

            if !note.isEmpty {
                Section {
                    Text(note).font(.system(size: 12)).foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                }
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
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
        let meals = StatementEngine.meals(model.doc, officerID: officer.id)
        let data = StatementEngine.pdf(name: row.name,
                                       battalion: model.member?.battalionName ?? "سفرة",
                                       row: row, meals: meals,
                                       today: model.today.isEmpty ? DayText.today() : model.today)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("كشف-\(row.name).pdf")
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
        _ = await model.writeDoc("إرسال كشف " + officer.name) { doc in
            let next = StatementsEngine.marked(doc, officerID: officer.id, stamp: stamp)
            doc["sent"] = next["sent"] ?? doc["sent"] ?? [:]
        }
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

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(name).font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.label)
                Spacer()
                if let stamp {
                    Text("اتبعت " + stamp)
                        .font(.system(size: 11)).foregroundColor(Theme.green)
                        .environment(\.layoutDirection, .leftToRight)
                } else {
                    Text("لسه").font(.system(size: 11)).foregroundColor(Theme.muted)
                }
            }
            Text(phoneLine)
                .font(.system(size: 11))
                .foregroundColor(phoneTint)
                .environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 12) {
                if hasFile {
                    Button("شارك الكشف", action: onShare)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.terra)
                } else {
                    Button("جهّز الكشف", action: onPrepare)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.terra)
                }
                if canMark {
                    Button("تم", action: onMark)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.green)
                }
                if marked {
                    Button("ارجّع العلامة", action: onUnmark)
                        .font(.system(size: 12)).foregroundColor(Theme.muted)
                }
                Spacer()
            }
            .disabled(busy)
        }
    }
}
