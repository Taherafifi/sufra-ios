import SwiftUI

/// دفتر الخزنة: a manual movement in or out with a reason that is required, and the whole
/// book beside it with the balance after every line, compared with the counted figure.
struct CashBookView: View {
    @EnvironmentObject var model: AppModel

    @State private var direction = "in"
    @State private var amount = ""
    @State private var reason = ""
    @State private var date = ""
    @State private var countText = ""

    private let commonReasons = ["رجّعت فكة من جيبي", "مصروف نقدي", "سلفة", "تصحيح تسجيل", "عجز عدّ"]

    private var rows: [LedgerRow] { FinanceEngine.ledgerRows(model.doc, today: model.today) }
    private var bookBalance: Double { rows.last?.bal ?? 0 }
    private var counted: Double? { Double(countText.replacingOccurrences(of: ",", with: "")) }

    var body: some View {
        ScreenList("cashbook.root") {
            Section {
                CardBox {
                    MoneyLine(label: "الرصيد الحالي (دفتر)", value: bookBalance, bold: true)
                    if let counted {
                        let diff = counted - bookBalance
                        MoneyLine(label: "العدّ الفعلي", value: counted)
                        MoneyLine(label: abs(diff) < 0.5 ? "مطابق للدفتر" : (diff > 0 ? "زيادة" : "عجز"),
                                  value: abs(diff), tint: abs(diff) < 0.5 ? Theme.green : Theme.red, bold: true)
                    }
                }
                .listRowBackground(Theme.card)
            }

            Section {
                Picker("الحركة", selection: $direction) {
                    Text("دخلت الخزنة").tag("in")
                    Text("خرجت من الخزنة").tag("out")
                }
                .pickerStyle(.segmented)
                .listRowBackground(Theme.card)

                FieldRow(label: "المبلغ", text: $amount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "السبب", text: $reason, placeholder: "مثال: رجّعت فكة من جيبي")
                    .listRowBackground(Theme.card)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(commonReasons, id: \.self) { text in
                            Button { reason = text } label: {
                                Text(text).font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(Theme.gold.opacity(0.16))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .listRowBackground(Theme.card)
                FieldRow(label: "التاريخ", text: $date, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                PrimaryButton(title: "سجّل الحركة",
                              enabled: parseNumber(amount) > 0.005 && !reason.trimmingCharacters(in: .whitespaces).isEmpty) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            } header: {
                Text("حركة جديدة")
            }

            Section {
                FieldRow(label: "العدّ الفعلي (اختياري)", text: $countText, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
            } header: {
                Text("مقارنة بالعدّ")
            }

            Section {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.t).font(.system(size: 12)).foregroundColor(Theme.label)
                            Text(row.d.isEmpty ? "من غير تاريخ" : row.d)
                                .font(.system(size: 10)).foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            if row.i > 0 {
                                Text("+\(Theme.number(row.i))").font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.green)
                            }
                            if row.o > 0 {
                                Text("−\(Theme.number(row.o))").font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.red)
                            }
                            Text("الرصيد \(Theme.number(row.bal))")
                                .font(.system(size: 10)).foregroundColor(Theme.muted)
                        }
                        .environment(\.layoutDirection, .leftToRight)
                    }
                    .listRowBackground(Theme.card)
                }
            } header: {
                Text("الدفتر (\(rows.count) حركة)")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("دفتر الخزنة")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func save() async {
        let value = parseNumber(amount)
        let why = reason.trimmingCharacters(in: .whitespaces)
        let day = date.isEmpty ? model.today : date
        let ok = await model.writeDoc("\(direction == "in" ? "دخل" : "خرج") \(Theme.number(value)) جنيه — \(why)") { doc in
            var moves = doc["mv"] as? [[String: Any]] ?? []
            moves.append(["dir": direction, "a": (value * 100).rounded() / 100,
                          "why": why, "d": day, "p": doc["per"] ?? 0])
            doc["mv"] = moves
        }
        if ok {
            amount = ""
            reason = ""
            date = ""
        }
    }
}
