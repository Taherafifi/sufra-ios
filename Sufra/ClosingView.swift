import SwiftUI

/// التقفيل: the balance sheet, in one place, in the shape he approved and the web app draws.
/// It reads top to bottom as one card: what was actually collected into the drawer, then
/// ليّا, everything the mess holds and is owed, then عليّا, what it owes the suppliers,
/// then فلوس الميس, ليّا minus عليّا, and the line that says that same figure is what the
/// officers paid in plus what last month carried. The card is BalanceEngine.closingCard, so
/// this screen cannot disagree with the figures it is judged by.
///
/// It used to add a bucket of its own, «اتصرف وضاع», holding the officers' food as money
/// spent and gone. That food is already inside what each officer owes, so it was counted
/// twice, and the suppliers' debt sat on the wrong side of the sheet as well. On his own
/// document the three buckets showed a gap of 611.87 on a book that balances to zero.
struct ClosingView: View {
    @EnvironmentObject var model: AppModel

    @State private var counted = ""

    private var stockValue: Double { StockEngine.compute(model.doc).totalValue }
    private var card: ClosingCard {
        BalanceEngine.closingCard(model.doc, stockValue: stockValue, counted: countValue)
    }
    /// What the drawer should hold by the book, before any count replaces it.
    private var expectedCash: Double { FinanceEngine.cash(model.doc) }

    private var countValue: Double? {
        let text = counted.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : parseNumber(text)
    }

    /// The count already written into today's day close. The audit reads this figure, so the
    /// screen has to show it too, or a recorded surplus exists in the audit and nowhere else.
    private var recordedCount: Double? {
        model.doc.days.first { $0.d == model.today && $0.cnt != nil }?.cnt
    }

    /// What the books expected when that count was taken, not now. Money that moved afterwards is
    /// not a gap in the count, and this screen is where he decides to put a gap on somebody.
    private var recordedExpected: Double {
        model.doc.days.first { $0.d == model.today && $0.cnt != nil }?.exp ?? expectedCash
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
                    if let recorded = recordedCount {
                        TextLine(label: "العدّ المسجّل في تقفيل اليوم", value: Theme.number(recorded))
                        let dg = recorded - recordedExpected
                        MoneyLine(label: dg >= 0 ? "زيادة عن الدفتر" : "عجز عن الدفتر",
                                  value: abs(dg),
                                  tint: dg >= 0 ? Theme.green : Theme.red)
                    }
                }
                .listRowBackground(Theme.card)
            }

            Section {
                MoneyLine(label: "اللي اتحصّل من الضباط ودخل الخزنة", value: card.collected, bold: true)
                    .listRowBackground(Theme.card)
                Text("أساسي الميس اللي لسه واقف: اللي دفعوه وما أكلوهوش لسه. تصفية اتدفعت بتقفله هو كمان، لأن الفلوس اللي كان بيحتفظ بيها الميس خرجت وقتها.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("أساسي الميس المدفوع فعلاً")
            }

            Section {
                ForEach(card.liyya, id: \.label) { line in
                    MoneyLine(label: line.label, value: line.value)
                        .listRowBackground(Theme.card)
                }
                MoneyLine(label: "الإجمالي", value: card.liyyaTotal, bold: true)
                    .listRowBackground(Theme.card)
                ForEach(card.custody, id: \.label) { line in
                    Text(line.value < 0
                         ? "الميس مديون لـ \(line.label) \(Theme.number(abs(line.value)))"
                         : "عهدة مع \(line.label) \(Theme.number(line.value))")
                        .font(.system(size: 11))
                        .foregroundColor(line.value < 0 ? Theme.red : Theme.muted)
                        .listRowBackground(Theme.card)
                }
                if card.wasteDistributed > 0.005 {
                    Text("من اللي على الضباط \(Theme.number(card.wasteDistributed)) هالك موزّع على الوجبات، اتحسب عليهم زي الأكل. الهالك اللي على الميس بيتخصم لوحده تحت.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }
            } header: {
                Text("ليّا")
            }

            Section {
                ForEach(card.aleyya, id: \.label) { line in
                    MoneyLine(label: line.label, value: line.value)
                        .listRowBackground(Theme.card)
                }
                MoneyLine(label: "الإجمالي", value: card.aleyyaTotal, bold: true)
                    .listRowBackground(Theme.card)
                MoneyLine(label: "فلوس الميس (ليّا − عليّا)", value: card.mess, bold: true)
                    .listRowBackground(Theme.card)
            } header: {
                Text("عليّا")
            }

            Section {
                Text("فلوس الميس = \(Theme.number(card.liyyaTotal)) − \(Theme.number(card.aleyyaTotal)) = \(Theme.number(card.mess))")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                    .listRowBackground(Theme.card)
                MoneyLine(label: "المرحّل من الشهر اللي فات (فلوس الميس)", value: card.carried)
                    .listRowBackground(Theme.card)
                MoneyLine(label: "− هالك على الميس", value: card.wasteLoss)
                    .listRowBackground(Theme.card)
                MoneyLine(label: "− ضيوف على الميس", value: card.freeGuests)
                    .listRowBackground(Theme.card)
                MoneyLine(label: "= أساسي الميس + المرحّل − هالك − ضيوف", value: card.mineTotal, bold: true)
                    .listRowBackground(Theme.card)
            }

            Section {
                Text(equationLine)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                    .listRowBackground(Theme.card)
                Text(checkLine)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(card.balances ? Theme.green : Theme.red)
                    .listRowBackground(Theme.card)
                if card.balances {
                    Text("ليّا = الكاش + البضاعة + النثريات المتبقية + الغاز + العهدة + اللي على العساكر + اللي على الضباط قبل أساسي الميس اللي دفعوه، بما فيهم اللي مرحّل عليهم من الشهر اللي فات + اللي على ضابط مشي. «قبل أساسي الميس» مقصودة: اللي دفعه واقف على الناحية التانية في «أساسي الميس اللي دخل الخزنة»، فلو اتخصم هنا كمان يبقى محسوب مرتين. وده غير «متبقى على الضباط» في الرئيسية: هناك السؤال هو اللي لسه بيتحصّل بعد الدفعة المقدّمة. عليّا = اللي للموردين. الفرق بينهم فلوس الميس، وهو نفسه أساسي الميس اللي لسه واقف + الرصيد المرحّل − الهالك − الضيوف.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }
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

    /// The sentence the card prints, with every number in it: the left side is what the mess
    /// holds less what it owes, the right side is what came in plus what was carried, less
    /// what was lost and what the guests ate. Both sides are printed, so neither can be
    /// restated as something else.
    private var equationLine: String {
        "فلوس الميس \(Theme.number(card.mess)) = أساسي الميس \(Theme.number(card.collected))"
            + " + المرحّل \(Theme.number(card.carried))"
            + " − هالك على الميس \(Theme.number(card.wasteLoss))"
            + " − ضيوف على الميس \(Theme.number(card.freeGuests))"
    }

    /// The line that says the two sides of that sentence agree, or says by how much they do
    /// not and that nothing is being explained away.
    private var checkLine: String {
        if card.balances {
            return "✓ الطرفين متساويين: ليّا ناقص عليّا = \(Theme.number(card.mess))، وأساسي الميس + المرحّل − هالك − ضيوف = \(Theme.number(card.mineTotal))"
        }
        return "✗ مش متساوي: ليّا ناقص عليّا = \(Theme.number(card.mess))، وأساسي الميس + المرحّل − هالك − ضيوف = \(Theme.number(card.mineTotal))، والفرق \(Theme.number(abs(card.difference))) جنيه"
    }

    /// The count against the book, written down as a custody line: a shortfall is owed by the
    /// Mays, an overage comes back to it. The figure compared is the ledger's own drawer, never
    /// the counted one, or the difference would always be zero.
    /// One shortage, one row, whichever screen he uses: the figure written is what the drawer is
    /// still off by, so a second press finds nothing left to record and writes nothing. Under half a
    /// pound is taken as agreed, the same slack the close uses.
    private func recordShortage() async {
        guard let countValue else { return }
        let diff = countValue - expectedCash
        guard abs(diff) >= BalanceEngine.countSlack else { return }
        let today = model.today
        let amount = (abs(diff) * 100).rounded() / 100
        _ = await model.writeDoc("عجز جرد \(Theme.number(amount)) جنيه — العدّ \(Theme.number(countValue)) والمتوقع \(Theme.number(expectedCash))") { doc in
            var cl = doc["cl"] as? [[String: Any]] ?? []
            var row: [String: Any] = ["id": UUID().uuidString,
                                      "who": "الميس", "a": amount, "d": today,
                                      "at": Date().timeIntervalSince1970 * 1000,
                                      "p": doc["per"] ?? 0, "sg": today]
            if diff < 0 {
                row["k"] = "adv"
                row["note"] = "عجز جرد"
            } else {
                row["k"] = "ret"
                row["note"] = "زيادة عدّ"
            }
            cl.append(row)
            doc["cl"] = cl
        }
    }
}
