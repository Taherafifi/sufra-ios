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
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: CashBookView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection {
                CardBox {
                    MoneyLine(label: "الرصيد الحالي (دفتر)", value: bookBalance, bold: true)
                    if let counted {
                        CashCompareRows(bookBalance: bookBalance, counted: counted)
                    }
                }
                .listRowBackground(Theme.card)
            }


            KitSection("مقارنة بالعدّ") {
                FieldRow(label: "العدّ الفعلي (اختياري)", text: $countText, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
            }


            KitSection("الدفتر (\(rows.count) حركة)") {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.t).font(.system(size: 12)).foregroundColor(Theme.label)
                            Text(row.d.isEmpty ? "من غير تاريخ" : HomeEngine.dayLabel(row.d))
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
            }


        }
        .navigationTitle("دفتر الخزنة")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The two rows that compare the counted drawer with the book, with the difference worked out once.
struct CashCompareRows: View {
    let bookBalance: Double
    let counted: Double

    private var diff: Double { counted - bookBalance }
    private var matches: Bool { abs(diff) < 0.5 }
    private var line: String {
        if matches { return "مطابق للدفتر" }
        return diff > 0 ? "زيادة" : "عجز"
    }
    private var tint: Color { matches ? Theme.green : Theme.red }

    var body: some View {
        MoneyLine(label: "العدّ الفعلي", value: counted)
        MoneyLine(label: line, value: abs(diff), tint: tint, bold: true)
    }
}
