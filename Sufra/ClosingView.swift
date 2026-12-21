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

    /// The count in the box (item 44). An empty box means «ما عدّيتش لسه»: the card falls back to
    /// the book and there is nothing to record. A written zero is a mistake, not a count, and text
    /// that is not a figure is refused: the month is never closed on a figure the app invented.
    private var countTaken: NumberField.Taken {
        NumberField.read(counted).take("الفلوس الفعلية في الخزنة", .count)
    }
    private var countValue: Double? { countTaken.figure }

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
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: ClosingView
            if let err = model.error {
            Text(err)
            .font(.system(size: 13))
            .foregroundColor(Theme.red)
            .kitRow()
            }
            WhiteCard("عدّ الخزنة") {
                LabeledField(label: "الفلوس الفعلية في الخزنة (بعد العدّ)", text: $counted,
                             keyboard: .decimalPad,
                             hint: NumberField.read(counted).typedRefusal("الفلوس الفعلية في الخزنة", need: .count))
                if let countValue {
                    AmountRow(label: "المتوقع من الدفتر", figure: Theme.number(expectedCash))
                    let diff = countValue - expectedCash
                    AmountRow(label: diff >= 0 ? "زيادة" : "عجز", figure: Theme.number(abs(diff)),
                              tint: diff >= 0 ? Theme.green : Theme.red)
                }
                if let recorded = recordedCount {
                    AmountRow(label: "العدّ المسجّل في تقفيل اليوم", figure: Theme.number(recorded))
                    let dg = recorded - recordedExpected
                    AmountRow(label: dg >= 0 ? "زيادة عن الدفتر" : "عجز عن الدفتر",
                              figure: Theme.number(abs(dg)),
                              tint: dg >= 0 ? Theme.green : Theme.red)
                }
            }
            .kitRow()

            VStack(alignment: .leading, spacing: 8) {
                SectionHead(title: "أساسي الميس المدفوع فعلاً")
                WhiteCard {
                    AmountRow(label: "اللي اتحصّل من الضباط ودخل الخزنة",
                              figure: Theme.number(card.collected), total: true)
                    Text("أساسي الميس اللي لسه واقف: اللي دفعوه وما أكلوهوش لسه. تصفية اتدفعت بتقفله هو كمان، لأن الفلوس اللي كان بيحتفظ بيها الميس خرجت وقتها.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
            }
            .kitRow()

            VStack(alignment: .leading, spacing: 8) {
                SectionHead(title: "ليّا")
                WhiteCard {
                    ForEach(card.liyya, id: \.label) { line in
                        AmountRow(label: line.label, figure: Theme.number(line.value))
                    }
                    AmountRow(label: "الإجمالي", figure: Theme.number(card.liyyaTotal), total: true)
                    ForEach(card.custody, id: \.label) { line in
                        Text(line.value < 0
                             ? "الميس مديون لـ \(line.label) \(Theme.number(abs(line.value)))"
                             : "عهدة مع \(line.label) \(Theme.number(line.value))")
                            .font(.system(size: 11))
                            .foregroundColor(line.value < 0 ? Theme.red : Theme.muted)
                    }
                    if card.wasteDistributed > 0.005 {
                        Text("من اللي على الضباط \(Theme.number(card.wasteDistributed)) هالك موزّع على الوجبات، اتحسب عليهم زي الأكل. الهالك اللي على الميس بيتخصم لوحده تحت.")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                }
            }
            .kitRow()

            VStack(alignment: .leading, spacing: 8) {
                SectionHead(title: "عليّا")
                WhiteCard {
                    ForEach(card.aleyya, id: \.label) { line in
                        AmountRow(label: line.label, figure: Theme.number(line.value))
                    }
                    AmountRow(label: "الإجمالي", figure: Theme.number(card.aleyyaTotal), total: true)
                }
            }
            .kitRow()

            HeroCard {
                HeroFigure(caption: "فلوس الميس (ليّا − عليّا)", value: Theme.number(card.mess))
                HeroNote(text: "فلوس الميس = ليّا \(Theme.number(card.liyyaTotal)) − عليّا \(Theme.number(card.aleyyaTotal)) = \(Theme.number(card.mess))")
            }
            .kitRow()

            WhiteCard {
                AmountRow(label: "المرحّل من الشهر اللي فات (فلوس الميس)",
                          figure: Theme.number(card.carried))
                AmountRow(label: "− هالك على الميس", figure: Theme.number(card.wasteLoss))
                AmountRow(label: "− ضيوف على الميس", figure: Theme.number(card.freeGuests))
                AmountRow(label: "= أساسي الميس + المرحّل − هالك − ضيوف",
                          figure: Theme.number(card.mineTotal), total: true)
                InsetNote(text: equationLine)
            }
            .kitRow()

            StatusCard(card.balances ? .good : .bad) {
                Text(checkLine)
                    .foregroundColor(card.balances ? Theme.green : Theme.red)
            }
            .kitRow()

            if card.balances {
                WhiteCard {
                    Text("ليّا = الكاش + البضاعة + النثريات المتبقية + الغاز + العهدة + اللي على العساكر + اللي على الضباط قبل أساسي الميس اللي دفعوه، بما فيهم اللي مرحّل عليهم من الشهر اللي فات + اللي على ضابط مشي. «قبل أساسي الميس» مقصودة: اللي دفعه واقف على الناحية التانية في «أساسي الميس اللي دخل الخزنة»، فلو اتخصم هنا كمان يبقى محسوب مرتين. وده غير «متبقى على الضباط» في الرئيسية: هناك السؤال هو اللي لسه بيتحصّل بعد الدفعة المقدّمة. عليّا = اللي للموردين. الفرق بينهم فلوس الميس، وهو نفسه أساسي الميس اللي لسه واقف + الرصيد المرحّل − الهالك − الضيوف.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                .kitRow()
            }

            // a press that cannot record anything says why instead of doing nothing (١٦٦)
            PrimaryButton(title: "سجّل عجز الجرد لو في فرق", enabled: shortageGate == nil) {
                Task { await recordShortage() }
            }
            .kitRow()
            if let reason = shortageGate {
                Text(reason).font(.system(size: 11)).foregroundColor(Theme.muted)
                    .kitRow()
            }


            Text("لو العدّ مختلف، الفرق بيتسجل قيد باسمه (عجز جرد) — يتسجل مش يتفسر.")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .padding(.horizontal, 4)
                .kitRow()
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
    /// Why «سجّل عجز الجرد» cannot act, or nil when it can (١٦٦).
    private var shortageGate: String? {
        guard let countValue else { return "اكتب العدّ الأول." }
        return ActionReply.blocked(amount: countValue - expectedCash,
                                   below: BalanceEngine.countSlack,
                                   reason: "مفيش فرق يتسجل — الفرق أقل من نص جنيه.")
    }

    private func recordShortage() async {
        guard let countValue = countTaken.figure else { model.error = countTaken.sentence; return }
        let diff = countValue - expectedCash
        guard abs(diff) >= BalanceEngine.countSlack else {
            model.error = "العدّ \(Theme.number(countValue)) مطابق للدفتر \(Theme.number(expectedCash))، مفيش فرق يتسجل."
            return
        }
        // اليوم بيتحسب من الساعة هنا، مش من قيمة اتقرت وقت فتح الشاشة: صف العجز كان بياخد
        // يوم أمس لو التطبيق فضل مفتوح عبر نص الليل
        let today = BooksTime.today()
        let amount = (abs(diff) * 100).rounded() / 100
        guard var cl = model.writableRows("cl") else { model.refuseRowsWrite(); return }
        var row: [String: Any] = ["id": UUID().uuidString,
                                  "who": "الميس", "a": amount, "d": today,
                                  "at": Date().timeIntervalSince1970 * 1000,
                                  "p": model.rawDoc["per"] ?? 0, "sg": today]
        if diff < 0 {
            row["k"] = "adv"
            row["note"] = "عجز جرد"
        } else {
            row["k"] = "ret"
            row["note"] = "زيادة عدّ"
        }
        cl.append(row)
        _ = await model.writeDoc("عجز جرد \(Theme.number(amount)) جنيه — العدّ \(Theme.number(countValue)) والمتوقع \(Theme.number(expectedCash))") { doc in
            doc["cl"] = cl
        }
    }
}
