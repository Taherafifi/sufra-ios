import SwiftUI

/// دفتر الخزنة: the whole book with the balance after every line, compared with the counted
/// figure. Every pound in it came through a movement that has an owner — a payment, a deposit,
/// a purchase, a custody — so there is no free entry to add here.
struct CashBookView: View {
    @EnvironmentObject var model: AppModel

    @State private var countText = ""

    private var rows: [LedgerRow] { FinanceEngine.ledgerRows(model.doc, today: model.today) }
    private var bookBalance: Double { rows.last?.bal ?? 0 }
    private var saved: Double? { CashCount.value(model.rawDoc) }
    /// What the screen compares with: what he is typing, or what the document already holds.
    private var counted: Double? {
        let typed = countText.trimmingCharacters(in: .whitespaces)
        return typed.isEmpty ? saved : CashCount.typed(typed)
    }
    private var savedLine: String {
        guard let saved = saved else {
            return "لسه مفيش عدّ محفوظ. العدّ بيتحفظ على الفترة، وقفل الشهر بيقراه."
        }
        let day = CashCount.day(model.rawDoc)
        let when = day.isEmpty ? "من غير يوم" : HomeEngine.dayLabel(day)
        return "آخر عدّ محفوظ: " + Theme.number(saved) + " — " + when
    }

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

            // ١٣٨: الشاشة ما كانتش بتقول فين تتكتب الحركة، فاللي بيدوّر على زرار «إضافة حركة»
            // ما كانش بيلاقيه. السطور دي بتسمّي كل مصدر زي ما `FinanceEngine.ledgerRows` بيقراه.
            KitSection {
                Text("الدفتر ده للقراءة — مفيش حركة بتتكتب منه. كل سطر جايب من الشاشة اللي حصلت فيها: التحصيل (دفعة من ضابط)، إيداع أساسي الميس وتكملته، كاش ضيف، عهدة ورجوع عهدة، شراء بضاعة، المصروف وسداد المورد، تصفية ضابط، وتحصيل عجز استلام. الرصيد الافتتاحي من رصيد البداية.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
                Text("العدّ اللي بتكتبه تحت بيتسجل للمقارنة بس، ومش بيحرّك الدفتر ولا بيضيف سطر في الدفتر.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }


            KitSection("مقارنة بالعدّ") {
                FieldRow(label: "العدّ الفعلي (اختياري)", text: $countText, keyboard: .decimalPad, latin: true,
                         hint: NumberField.read(countText).typedRefusal("العدّ الفعلي", need: .countOptional), digitsOnly: true)
                    .listRowBackground(Theme.card)
                Button("سجّل العدّ") { Task { await saveCount() } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
                Text(savedLine)
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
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

    /// The count is a fact about the drawer, so it is written the moment he says it. The field used
    /// to be screen state only: the figure he typed was gone the moment the screen closed, and the
    /// month close kept waiting for a count nobody could record.
    private func saveCount() async {
        let typed = countText.trimmingCharacters(in: .whitespaces)
        guard !typed.isEmpty else {
            model.error = "اكتب اللي عدّيته الأول"
            return
        }
        guard let value = CashCount.typed(typed) else {
            model.error = "العدّ مش رقم — اكتب المبلغ بالأرقام، ومن غير سالب"
            return
        }
        let now = Date().timeIntervalSince1970 * 1000
        let ok = await model.writeDoc("عدّ الخزنة " + Theme.number(value)) { doc in
            doc = CashCount.recorded(doc, value: value, day: model.today, at: now, period: model.doc.per)
        }
        if ok { countText = "" }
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
