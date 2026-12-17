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

    /// The figure this sheet acts on and the one the payment row carries.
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

    /// The payment row written when the settle is confirmed: the sheet's own figure, not a
    /// recomputed one, and the officer's name on the row so the line keeps a name after he leaves
    /// the roll.
    static func paymentRow(officerID: String, name: String, amount: Double, date: String,
                           receivedBy: String, id: String = UUID().uuidString,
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
        row["r"] = receivedBy.trimmingCharacters(in: .whitespaces).isEmpty ? "الخزنة" : receivedBy
        return row
    }
}

/// The sheet itself: his figures, the two ways it can end, and one button that writes the number
/// on the screen.
struct SettleSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let row: AccountRow

    @State private var date = ""
    @State private var busy = false
    @State private var note = ""

    private var line: SettleLine {
        let officer = model.doc.officers.first { $0.id == row.officerID }
        return SettleEngine.line(officerID: row.officerID,
                                 name: row.name,
                                 balance: row.balance,
                                 feePaid: officer?.dep ?? 0,
                                 feeRequired: officer.map { RosterEngine.required(model.doc, $0) }
                                     ?? model.doc.fee,
                                 periodStart: model.doc.perStart,
                                 today: model.today)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("تصفية \(row.name)") {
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
                Section {
                    Text("الصافي = حسابه الحالي − أساسي الميس اللي دفعه. اللي دفعه بيتحسب دفعة مقدّمة على اللي أكله، فمش بيتخصم مرتين. نصيبه عن أيام الخدمة بيتسجل مع التصفية وبس، ومش بيدخل في الصافي.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                }
                Section {
                    if line.hePays > 0.005 {
                        HStack {
                            Text("المبلغ").font(.system(size: 13)).foregroundColor(Theme.muted)
                            Spacer()
                            Text(Theme.number(line.hePays))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.label)
                                .environment(\.layoutDirection, .leftToRight)
                                .accessibilityIdentifier("settle.amount")
                        }
                        HStack {
                            Text("التاريخ").font(.system(size: 13)).foregroundColor(Theme.muted)
                            TextField(model.today, text: $date)
                                .multilineTextAlignment(.trailing)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                    } else {
                        Text(line.messPays > 0.005
                             ? "الميس هو اللي بيدفع له \(Theme.number(line.messPays)) جنيه. مفيش دفعة تتسجل عليه: سجّلها من «مصروف» باسمه."
                             : "حسابه خالص، مفيش دفعة تتسجل.")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                    }
                }
                if !note.isEmpty {
                    Section {
                        Text(note).font(.system(size: 12)).foregroundColor(Theme.terra)
                    }
                }
            }
            .navigationTitle("تصفية")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } }
                if line.hePays > 0.005 {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(busy ? "بيسجّل..." : "سجّل التصفية") { Task { await save() } }
                            .disabled(busy)
                    }
                }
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

    private func save() async {
        busy = true
        defer { busy = false }
        note = ""
        let settled = line
        let ok = await model.settleOfficer(settled, date: date.isEmpty ? model.today : date)
        if ok {
            dismiss()
        } else {
            note = model.error ?? "التصفية ما اتسجلتش."
        }
    }
}
