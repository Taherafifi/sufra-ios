import SwiftUI

/// تصفية ضابط: one officer's account closed out, on his own rule.
///
/// His words: an officer pays 750 أساسي, eats 350, and gets 400 back. So the net is what the
/// accounts charge him minus the fee he actually paid — `balance − feePaid`. The prorated fee is a
/// line on this sheet and a figure in the record, and it does not move the net: a full month and
/// 17 days out of 31 both read «ياخد 400».
struct SettleLine {
    let officerID: String
    let name: String
    /// what the accounts charge him: his meals, his incidentals, his gas, his carried balance
    let balance: Double
    /// أساسي الميس اللي دفعه فعلاً
    let feePaid: Double
    /// المطلوب منه
    let feeRequired: Double
    /// نصيبه من المقرر عن أيام الخدمة: a display line and part of the record, never part of the net
    let feeProrated: Double

    /// The figure this sheet acts on and the one the movement carries.
    var net: Double { SettleEngine.rd(balance - feePaid) }
    /// what he hands over, when he hands anything over
    var hePays: Double { net > 0.005 ? net : 0 }
    /// what the mess pays him back, when the fee he paid is more than he consumed
    var messPays: Double { net < -0.005 ? -net : 0 }

    var headline: String {
        if net > 0.005 { return "يدفع " + Theme.number(net) }
        if net < -0.005 { return "ياخد " + Theme.number(-net) }
        return "خالص"
    }
}

enum SettleEngine {

    static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// His share of the fee for the days he served. Display and record only: nothing here reaches
    /// the net, because the fee that counts is the one he actually paid.
    static func prorated(fee: Double, servedDays: Double, periodDays: Double) -> Double {
        guard fee > 0, periodDays > 0 else { return 0 }
        let days = min(max(servedDays, 0), periodDays)
        return rd(fee * days / periodDays)
    }

    /// The days of the open period that have passed, and how many the period has. A period with no
    /// start date has no answer, and the sheet then shows the whole required fee as the prorated one.
    static func days(periodStart: String, today: String,
                     calendar: Calendar = .current) -> (served: Double, total: Double)? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        guard let start = f.date(from: periodStart), let now = f.date(from: today) else { return nil }
        guard let month = calendar.range(of: .day, in: .month, for: start) else { return nil }
        let total = Double(month.count)
        let from = calendar.startOfDay(for: start)
        let to = calendar.startOfDay(for: now)
        let served = Double((calendar.dateComponents([.day], from: from, to: to).day ?? 0) + 1)
        return (min(max(served, 1), total), total)
    }

    /// The sheet's whole answer, decided in one place so both cases can be pinned by a test.
    static func line(officerID: String, name: String, balance: Double, feePaid: Double,
                     feeRequired: Double, periodStart: String, today: String) -> SettleLine {
        var prorated = feeRequired
        if let span = days(periodStart: periodStart, today: today) {
            prorated = self.prorated(fee: feeRequired, servedDays: span.served, periodDays: span.total)
        }
        return SettleLine(officerID: officerID, name: name, balance: balance,
                          feePaid: feePaid, feeRequired: feeRequired, feeProrated: prorated)
    }

    /// Which way the money moves when the account is settled: in when he pays what he owes, out
    /// when the fee he paid is more than he consumed.
    enum Direction {
        case incoming
        case outgoing
    }

    /// The line written on the cash movement, and on the log, saying why the money moved: he left
    /// the mess. Both directions say it, because both of them are a departure settlement.
    static func reason(name: String, direction: Direction) -> String {
        switch direction {
        case .incoming:
            return "تصفية " + name + " — سدّد حسابه وساب الميس"
        case .outgoing:
            return "تصفية " + name + " — خرج من الميس"
        }
    }

    /// The payment row written when the money actually moved: the figure the settle carries at the
    /// moment of payment (brought up to the account by `markedPaid`), the officer's name on the row so
    /// the line keeps a name after he leaves the roll, and `why` so the money record prints the reason.
    static func paymentRow(officerID: String, name: String, amount: Double, date: String,
                           receivedBy: String, why: String = "",
                           id: String = UUID().uuidString,
                           at millis: Double = (Date().timeIntervalSince1970 * 1000).rounded())
        -> [String: Any] {
        var row: [String: Any] = [
            "id": id,
            "o": officerID,
            "n": name,
            "a": rd(amount),
            "d": date,
            "at": millis
        ]
        if !why.isEmpty { row["why"] = why }
        row["r"] = receivedBy.trimmingCharacters(in: .whitespaces).isEmpty ? "الخزنة" : receivedBy
        return row
    }

    /// The cash that leaves the drawer: a spend against his own name, carrying `k: "settle"` so the
    /// books do not read it as a payment against a supplier's debt, and `why` so the till says he
    /// left the mess instead of leaving a bare «سداد لـ».
    static func settleOutRow(name: String, amount: Double, date: String, period: Double,
                             why: String, id: String = UUID().uuidString,
                             at millis: Double = (Date().timeIntervalSince1970 * 1000).rounded())
        -> [String: Any] {
        ["id": id,
         "who": name,
         "a": rd(amount),
         "d": date,
         "p": period,
         "at": millis,
         "k": "settle",
         "why": why]
    }
}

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
                                     ?? model.doc.fee,
                                 periodStart: model.doc.perStart,
                                 today: model.today)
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
                        figure("نصيبه عن أيام الخدمة وقتها", settled.feeProrated)
                        Text("حسابه مقفول بتصفية اتدفعت"
                             + (settled.d.isEmpty ? "." : " في " + HomeEngine.dayLabel(settled.d) + ".")
                             + " الأرقام دي هي اللي اتسجلت، ومفيش حساب جديد بيتعمل هنا.")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                            .accessibilityIdentifier("settle.closed")
                    } else {
                        figure("حسابه الحالي (أكل ونثريات وغاز ومرحّل)", line.balance)
                        figure("أساسي الميس اللي دفعه", line.feePaid)
                        figure("أساسي الميس المقرر عليه", line.feeRequired)
                        figure("نصيبه عن أيام الخدمة", line.feeProrated)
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
                    Text("الصافي = حسابه الحالي − أساسي الميس اللي دفعه. اللي دفعه بيتحسب دفعة مقدّمة على اللي أكله، فمش بيتخصم مرتين. نصيبه عن أيام الخدمة بيتسجل مع التصفية وبس، ومش بيدخل في الصافي.")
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } }
                if let record, !record.paid {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(busy ? "بيسجّل..." : "المبلغ اتحرك") { confirmPaid = true }
                            .disabled(busy)
                    }
                } else if record == nil, abs(line.net) > 0.005 {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(busy ? "بيسجّل..." : "سجّل التصفية") { Task { await save() } }
                            .disabled(busy)
                    }
                }
            }
        }
            // the save error belongs to the attempt, not to the screen behind the sheet: it goes
            // when the sheet goes, and a fresh sheet never opens on the last one's failure
            .onAppear { model.error = nil }
            .onDisappear { model.error = nil }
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
