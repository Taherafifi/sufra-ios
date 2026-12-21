import SwiftUI

/// The sheet itself: his figures, the amount, and then the question that decides whether the till
/// moves — «اتدفع» or «لسه». Recording the settle moves nothing; only the answer does.
struct SettleSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let row: AccountRow

    @State private var date = ""
    @State private var busy = false
    @State private var note = ""
    @State private var confirmCancel = false
    @State private var confirmPaid = false
    @State private var confirmRestore = false

    private var line: SettleLine {
        let officer = model.doc.officers.first { $0.id == row.officerID }
        return SettleEngine.line(officerID: row.officerID,
                                 name: row.name,
                                 balance: row.balance,
                                 feePaid: officer.map { FinanceEngine.feePaid(model.doc, $0) } ?? 0,
                                 feeRequired: officer.map { RosterEngine.required(model.doc, $0) }
                                     ?? model.doc.fee)
    }

    private var record: SettleRecord? { SettleEngine.settle(model.doc, officerID: row.officerID) }

    var body: some View {
        NavigationStack {
            Form {
                Section("تصفية \(row.name)") {
                    if let settled = record, settled.paid {
                        // his account is closed by a settle that was paid: the sheet shows what was
                        // recorded, never a fresh net that reads as owed again
                        figure("الصافي وقت التصفية", abs(settled.net))
                        figure("أساسي الميس اللي دفعه وقتها", settled.feePaid)
                        Text("حسابه مقفول بتصفية اتدفعت"
                             + (settled.d.isEmpty ? "." : " في " + HomeEngine.dayLabel(settled.d) + ".")
                             + " الأرقام دي هي اللي اتسجلت، ومفيش حساب جديد بيتعمل هنا.")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                            .accessibilityIdentifier("settle.closed")
                    } else {
                        figure("حسابه الحالي (أكل ونثريات وغاز ومرحّل)", line.balance)
                        figure("أساسي الميس اللي دفعه", line.feePaid)
                        figure("أساسي الميس المقرر عليه", line.feeRequired)
                        HStack {
                            Text("الصافي").font(.system(size: 14, weight: .semibold))
                            Spacer()
                            Text(line.headline)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(tint)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        .accessibilityIdentifier("settle.net")
                    }
                }

                KitSection {
                    Text("الصافي = حسابه الحالي − أساسي الميس اللي دفعه. اللي دفعه بيتحسب دفعة مقدّمة على اللي أكله، فمش بيتخصم مرتين.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                }


                KitSection {
                    if let record {
                        SettleStateRows(record: record)
                        // an unpaid settle follows the numbers: if they moved after it was recorded,
                        // the difference is said here, before the press, and the payment takes the
                        // figure the sheet is showing
                        if let moved = SettleEngine.movedNote(model.doc, record) {
                            Text(moved)
                                .font(.system(size: 11)).foregroundColor(Theme.terra)
                                .accessibilityIdentifier("settle.moved")
                        }
                        // the honest way out of a settle recorded on the wrong man: take the row
                        // back. «المبلغ اتحرك» stays the answer only for money that moved.
                        if !record.paid {
                            Button(role: .destructive) {
                                confirmCancel = true
                            } label: {
                                Text("إلغاء التصفية").font(.system(size: 13, weight: .semibold))
                            }
                            .accessibilityIdentifier("settle.cancel")
                        } else {
                            // the way back from a press by mistake: his row is on the record, so he
                            // comes back exactly as he was — until the month closes
                            Button(role: .destructive) {
                                confirmRestore = true
                            } label: {
                                Text("رجّعه للضباط").font(.system(size: 13, weight: .semibold))
                            }
                            .accessibilityIdentifier("settle.restore")
                            Text("الرجوع متاح لحد ما الشهر يتقفل. بعد القفل مفيش رجوع.")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                        }
                    } else if abs(line.net) > 0.005 {
                        HStack {
                            Text("المبلغ").font(.system(size: 13)).foregroundColor(Theme.muted)
                            Spacer()
                            Text(Theme.number(abs(line.net)))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.label)
                                .environment(\.layoutDirection, .leftToRight)
                                .accessibilityIdentifier("settle.amount")
                        }
                        HStack {
                            Text("التاريخ").font(.system(size: 13)).foregroundColor(Theme.muted)
                            TextField(model.today, text: $date)
                                .multilineTextAlignment(.trailing)
                        }
                    } else {
                        Text("حسابه خالص، مفيش حركة تتسجل.")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                    }
                }


                if !note.isEmpty {
                    KitSection {
                        Text(note).font(.system(size: 12)).foregroundColor(Theme.terra)
                    }

                }
            }
            .navigationTitle("تصفية")
            .navigationBarTitleDisplayMode(.inline)
            .alert("المبلغ اتحرك؟", isPresented: $confirmPaid) {
                Button("المبلغ اتحرك") {
                    Task { if let rec = record { await markPaid(rec) } }
                }
                Button("رجوع", role: .cancel) { }
            } message: {
                Text("هيتكتب خروج الفلوس من الخزنة، وهو هيخرج من الضباط ومن كل شاشة بتتعامل معاه، وبياناته تفضل في الدفاتر للقراءة بس. الرجوع متاح لحد ما الشهر يتقفل، وبعد القفل مفيش رجوع.")
            }
            .alert("رجّعه للضباط؟", isPresented: $confirmRestore) {
                Button("رجّعه للضباط") {
                    Task { if let rec = record { await restore(rec) } }
                }
                Button("رجوع", role: .cancel) { }
            } message: {
                Text("هيرجع على القايمة ببياناته وحسابه زي ما كان، والفلوس اللي اتحركت في التصفية هتتشال من الخزنة. بعد قفل الشهر مفيش رجوع.")
            }
            .alert("إلغاء التصفية؟", isPresented: $confirmCancel) {
                Button("إلغاء التصفية", role: .destructive) {
                    Task { if let rec = record { await cancelSettle(rec) } }
                }
                Button("رجوع", role: .cancel) { }
            } message: {
                Text("هيتشال سطر التصفية وبس. مفيش فلوس اتحركت، فمفيش حاجة ترجع.")
            }
            .toolbar { sheetToolbar }
        }
            // the save error belongs to the attempt, not to the screen behind the sheet: it goes
            // when the sheet goes, and a fresh sheet never opens on the last one's failure
            .onAppear { model.error = nil }
            .onDisappear { model.error = nil }
    }

    /// الشريط: فروع كتير جوّه `.toolbar` وقفت الـtype-checker مرتين
    /// («unable to type-check this expression in reasonable time» في #300 و#308)، فالحالة بقت
    /// قيمة واحدة والقرار في دالة، والشريط بقى ToolbarItem واحد.
    private enum SheetAction { case paid, record, closeAtZero }

    private var action: SheetAction? {
        if let record { return record.paid ? nil : .paid }
        return abs(line.net) > 0.005 ? .record : .closeAtZero
    }

    private func title(_ a: SheetAction) -> String {
        switch a {
        case .paid: return busy ? "بيسجّل..." : "المبلغ اتحرك"
        case .record: return busy ? "بيسجّل..." : "سجّل التصفية"
        case .closeAtZero: return busy ? "بيقفل..." : "اقفل حسابه"
        }
    }

    private func perform(_ a: SheetAction) {
        switch a {
        case .paid: confirmPaid = true
        case .record: Task { await save() }
        case .closeAtZero: Task { await closeAtZero() }
        }
    }

    @ToolbarContentBuilder
    private var sheetToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } }
        if let action {
            ToolbarItem(placement: .confirmationAction) {
                Button(title(action)) { perform(action) }
                    .disabled(busy)
                    .accessibilityIdentifier(action == .closeAtZero ? "settle.closeZero" : "settle.action")
            }
        }
    }

    private var tint: Color {
        if line.net > 0.005 { return Theme.red }
        return line.net < -0.005 ? Theme.green : Theme.muted
    }

    private func figure(_ label: String, _ value: Double) -> some View {
        HStack {
            Text(label).font(.system(size: 12)).foregroundColor(Theme.muted)
            Spacer()
            Text(Theme.number(value))
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.label)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    /// The first press: the settle is recorded with its amount and says «لسه». No money moves.
    private func save() async {
        busy = true
        defer { busy = false }
        note = ""
        let settled = line
        if await model.recordSettle(settled, date: date.isEmpty ? model.today : date) {
            note = "التصفية اتسجلت ولسه ما اتدفعتش. الخزنة ما اتحركتش. لما المبلغ يتحرك اضغط «المبلغ اتحرك»."
        } else {
            note = model.error ?? "التصفية ما اتسجلتش."
        }
    }

    /// حسابه خالص: بيقفل بسطر تصفية صفر. مفيش فلوس بتتحرك، والسطر بيسيب أثر إن حسابه اتسوّى.
    private func closeAtZero() async {
        busy = true
        defer { busy = false }
        note = ""
        if await model.recordZeroSettle(officerID: line.officerID, name: line.name,
                                        date: date.isEmpty ? model.today : date) {
            note = "حسابه اتقفل بسطر تصفية صفر. مفيش فلوس اتحركت، وخروجه من القايمة بقى مسموح."
        } else {
            note = model.error ?? "الحساب ما اتقفلش."
        }
    }

    /// Taking back a settle that has not been paid. Nothing moves, so nothing is undone.
    private func cancelSettle(_ record: SettleRecord) async {
        busy = true
        defer { busy = false }
        note = ""
        if await model.cancelSettle(record.id) {
            note = "التصفية اتلغت. حسابه رجع زي ما كان، والفلوس ما اتحركتش."
        } else {
            note = model.error ?? "التصفية ما اتلغتش."
        }
    }

    /// Putting him back on the roll from a press by mistake, before the month closes.
    private func restore(_ record: SettleRecord) async {
        busy = true
        defer { busy = false }
        note = ""
        if await model.restoreSettle(record.id) {
            note = "رجع على القايمة ببياناته وحسابه زي ما كان، والفلوس رجعت زي ما كانت."
        } else {
            note = model.error ?? "ما رجعش."
        }
    }

    /// The answer that the money moved: the movement is written against the settle's own id, once.
    private func markPaid(_ record: SettleRecord) async {
        busy = true
        defer { busy = false }
        note = ""
        if await model.confirmSettlePaid(record.id) {
            note = "اتدفعت، والخزنة اتحركت، وهو خرج من الضباط. تقدر ترجّعه من هنا لحد ما الشهر يتقفل."
        } else {
            note = model.error ?? "ما اتسجلتش إن المبلغ اتحرك."
        }
    }
}

/// The state of a recorded settle, said plainly: «لسه» must never read as money moved.
struct SettleStateRows: View {
    let record: SettleRecord

    private var stateLine: String {
        if record.paid {
            return "اتدفع ✓ — الخزنة اتحركت بـ " + Theme.number(abs(record.net)) + " جنيه."
        }
        return "لسه — مسجّلة ومفيش فلوس اتحركت. الخزنة زي ما هي."
    }
    private var stateTint: Color { record.paid ? Theme.green : Theme.terra }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(record.amountText)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.label)
            Text(stateLine)
                .font(.system(size: 11))
                .foregroundColor(stateTint)
        }
        .accessibilityIdentifier("settle.state")
    }
}
