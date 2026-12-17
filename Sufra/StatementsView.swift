import SwiftUI

/// إرسال الكشوف لكل الضباط: one row per officer with his statement to hand over, a «تم» for each,
/// and one button for all of them. What it writes is the `sent` map the month close reads, so the
/// close's step says something true.
struct StatementsView: View {
    @EnvironmentObject var model: AppModel

    @State private var busy = false
    @State private var files: [String: URL] = [:]
    @State private var note = ""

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
                if !left.isEmpty {
                    Button(busy ? "بيسجّل..." : "تم لكل الضباط") {
                        Task { await markAll() }
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .disabled(busy)
                    .listRowBackground(Theme.card)
                }
            } header: {
                Text("الكشوف")
            } footer: {
                Text("«تم» معناها إن الكشف وصل للضابط. القفل بيقرا العلامة دي في خطوة إرسال الكشوف.")
            }

            Section {
                ForEach(officers) { officer in
                    let row = accounts.rows.first { $0.officerID == officer.id }
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(officer.name).font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.label)
                            Spacer()
                            if let stamp = sent[officer.id] {
                                Text("اتبعت " + stamp)
                                    .font(.system(size: 11)).foregroundColor(Theme.green)
                                    .environment(\.layoutDirection, .leftToRight)
                            } else {
                                Text("لسه").font(.system(size: 11)).foregroundColor(Theme.muted)
                            }
                        }
                        Text(officer.ph.isEmpty ? "مفيش رقم" : officer.ph)
                            .font(.system(size: 11))
                            .foregroundColor(officer.ph.isEmpty ? Theme.red : Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                        HStack(spacing: 12) {
                            if let row, let url = files[officer.id] {
                                ShareLink(item: url) {
                                    Text("شارك الكشف").font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(Theme.terra)
                                }
                            } else if row != nil {
                                Button("جهّز الكشف") { makeFile(officer) }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                            }
                            Button("تم") { Task { await mark(officer) } }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.green)
                            if sent[officer.id] != nil {
                                Button("ارجّع العلامة") { Task { await unmark(officer) } }
                                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                            }
                            Spacer()
                        }
                        .disabled(busy)
                    }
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

    private func markAll() async {
        busy = true
        defer { busy = false }
        let stamp = StatementsEngine.stamp(Date())
        let targets = officers
        _ = await model.writeDoc("إرسال الكشوف لكل الضباط") { doc in
            let next = StatementsEngine.markedAll(doc, officers: targets, stamp: stamp)
            doc["sent"] = next["sent"] ?? doc["sent"] ?? [:]
        }
    }
}
