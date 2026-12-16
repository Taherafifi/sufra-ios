import SwiftUI

/// دفتر الخزنة: the whole book with the balance after every line, compared with the counted
/// figure. Every pound in it came through a movement that has an owner — a payment, a deposit,
/// a purchase, a custody — so there is no free entry to add here.
struct CashBookView: View {
    @EnvironmentObject var model: AppModel

    @State private var countText = ""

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
}
