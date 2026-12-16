import SwiftUI

/// التقفيل: the balance sheet, in one place. One side is where the money went — still in the
/// drawer, on the shelf, in a cylinder, in someone's hands, owed by a soldier, owed by an
/// officer. The other side is where it came from: the deposits into the Mays, what last month
/// carried in, and what the suppliers are still owed. The two sides are the same list the rest
/// of the app is checked against, BalanceEngine.sides, so this screen cannot disagree with the
/// figures it is judged by.
///
/// It used to add a bucket of its own, «اتصرف وضاع», holding the officers' food as money spent
/// and gone. That food is already inside what each officer owes, so it was counted twice, and
/// the suppliers' debt sat on the wrong side of the sheet as well. On his own document the
/// three buckets showed a gap of 611.87 on a book that balances to zero.
struct ClosingView: View {
    @EnvironmentObject var model: AppModel

    @State private var counted = ""

    private var stockValue: Double { StockEngine.compute(model.doc).totalValue }
    private var sides: BalanceSides {
        BalanceEngine.sides(model.doc, stockValue: stockValue, counted: countValue)
    }
    /// What the drawer should hold by the book, before any count replaces it.
    private var expectedCash: Double { FinanceEngine.cash(model.doc) }

    private var countValue: Double? {
        let text = counted.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : parseNumber(text)
    }

    var body: some View {
        ScreenList("closing.root") {
            Section {
                CardBox("عدّ الخزنة") {
                    FieldRow(label: "الفلوس الفعلية في الخزنة (بعد العدّ)", text: $counted,
                             keyboard: .decimalPad, latin: true)
                    if let countValue {
                        MoneyLine(label: "المتوقع من الدفتر", value: expectedCash)
                        let diff = countValue - expectedCash
                        MoneyLine(label: diff >= 0 ? "زيادة" : "عجز", value: abs(diff),
                                  tint: diff >= 0 ? Theme.green : Theme.red, bold: true)
                    }
                }
                .listRowBackground(Theme.card)
            }

            Section {
                ForEach(sides.assets, id: \.label) { line in
                    MoneyLine(label: line.label, value: line.value)
                        .listRowBackground(Theme.card)
                }
                MoneyLine(label: "إجمالي اللي موجود واللي على الناس", value: sides.assetsTotal, bold: true)
                    .listRowBackground(Theme.card)
            } header: {
                Text("فين الفلوس")
            }

            Section {
                ForEach(sides.sources, id: \.label) { line in
                    MoneyLine(label: line.label, value: line.value)
                        .listRowBackground(Theme.card)
                }
                MoneyLine(label: "إجمالي المصادر", value: sides.sourcesTotal, bold: true)
                    .listRowBackground(Theme.card)
                MoneyLine(label: abs(sides.gap) < 0.5 ? "الطرفين متساويين" : "فرق",
                          value: abs(sides.gap),
                          tint: abs(sides.gap) < 0.5 ? Theme.green : Theme.red, bold: true)
                    .listRowBackground(Theme.card)
            } header: {
                Text("من فين جت")
            }

            Section {
                PrimaryButton(title: "سجّل عجز الجرد لو في فرق", enabled: countValue != nil) {
                    Task { await recordShortage() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("لو العدّ مختلف، الفرق بيتسجل قيد باسمه (عجز جرد) — يتسجل مش يتفسر.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("التقفيل")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The count against the book, written down as a custody line: a shortfall is owed by the
    /// Mays, an overage comes back to it. The figure compared is the ledger's own drawer, never
    /// the counted one, or the difference would always be zero.
    private func recordShortage() async {
        guard let countValue else { return }
        let diff = countValue - expectedCash
        guard abs(diff) > 0.005 else { return }
        let today = model.today
        _ = await model.writeDoc("عجز جرد \(Theme.number(abs(diff))) جنيه — العدّ \(Theme.number(countValue)) والمتوقع \(Theme.number(expectedCash))") { doc in
            var cl = doc["cl"] as? [[String: Any]] ?? []
            if diff < 0 {
                cl.append(["k": "adv", "who": "الميس", "a": ((-diff) * 100).rounded() / 100,
                           "d": today, "p": doc["per"] ?? 0, "sg": today, "note": "عجز جرد"])
            } else {
                cl.append(["k": "ret", "who": "الميس", "a": (diff * 100).rounded() / 100,
                           "d": today, "p": doc["per"] ?? 0, "note": "زيادة عدّ"])
            }
            doc["cl"] = cl
        }
    }
}
