import SwiftUI

/// قفل الشهر: the wizard, in order, then the lock. The lock opens only when every step is
/// done, unless the man ticks «اقفل حتى لو في خطوات ناقصة» and confirms a second time.
struct MonthCloseView: View {
    @EnvironmentObject var model: AppModel

    @State private var done: Set<String> = []
    @State private var force = false
    @State private var confirmForce = false

    private let steps: [(key: String, title: String, detail: String)] = [
        ("stock", "جرد المخزون", "عدّ الأصناف وسجّل الفعلي"),
        ("misc", "النثريات", "اكتب المتبقي من كل صنف آخر الشهر"),
        ("gas", "غاز الأنبوبة", "الغاز المتبقي والأنبوبة المستهلكة"),
        ("short", "عجز الاستلام والتسليم", "أي عجز على المسلِّم"),
        ("count", "عدّ الخزنة", "الفلوس الفعلية في الخزنة"),
        ("audit", "مراجعة البيانات", "مراجعة الأرقام قبل القفل"),
        ("statements", "إرسال الكشوف", "كشوف الضباط (ينفع تتخطى)"),
        ("backup", "نسخة احتياطية", "خد نسخة قبل القفل")
    ]

    private var accounts: Accounts { BalanceEngine.accounts(model.doc) }
    private var negativeStock: [StockLine] {
        StockEngine.compute(model.doc).lines.filter { $0.isNegative }
    }
    private var allDone: Bool { done.count >= steps.count }
    private var canLock: Bool { allDone || (force && confirmForce) }

    var body: some View {
        ScreenList("monthclose.root") {
            Section {
                CardBox {
                    TextLine(label: "الحالة", value: allDone ? "كل الخطوات خلصت." : "لسه في خطوات ناقصة.")
                    TextLine(label: "خطوات خلصت", value: "\(done.count) من \(steps.count)")
                }
                .listRowBackground(Theme.card)
            }

            Section {
                ForEach(steps, id: \.key) { step in
                    Button {
                        if done.contains(step.key) { done.remove(step.key) } else { done.insert(step.key) }
                    } label: {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: done.contains(step.key) ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(done.contains(step.key) ? Theme.green : Theme.muted)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(step.title).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Text(step.detail).font(.system(size: 11)).foregroundColor(Theme.muted)
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Theme.card)
                }
            } header: {
                Text("خطوات القفل")
            }

            if !negativeStock.isEmpty {
                Section {
                    ForEach(negativeStock) { line in
                        Text("\(line.name): رصيد \(Theme.number(line.qty)) — بالسالب")
                            .font(.system(size: 12)).foregroundColor(Theme.red)
                            .environment(\.layoutDirection, .leftToRight)
                            .listRowBackground(Theme.card)
                    }
                } header: {
                    Text("أرصدة سالبة")
                }
            }

            Section {
                if !allDone {
                    Toggle("اقفل حتى لو في خطوات ناقصة", isOn: $force)
                        .font(.system(size: 13))
                        .listRowBackground(Theme.card)
                    if force {
                        Toggle("أكد إنك عايز تقفل بالخطوات الناقصة", isOn: $confirmForce)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.red)
                            .listRowBackground(Theme.card)
                    }
                }
                PrimaryButton(title: "القفل", enabled: canLock) {
                    Task { await lock() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            } header: {
                Text("القفل")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("القفل بيحفظ الشهر بأرقامه، وبيرحّل الأرصدة للشهر الجديد: الكاش الموجود بيبقى رصيد البداية، والمصروف والوجبات القديمة بتفضل بأرقام فترتها.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("قفل الشهر")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func lock() async {
        let summary = MealEngine.summary(model.doc)
        let cash = FinanceEngine.cash(model.doc)
        let misc = BalanceEngine.miscUsed(model.doc)
        let label = "شهر \(Int(model.doc.per))"
        let month: [String: Any] = [
            "id": "m" + String(UUID().uuidString.prefix(8)),
            "label": label,
            "per": model.doc.per,
            "meals": Double(summary.count),
            "total": (summary.cost * 100).rounded() / 100,
            "average": (summary.average * 100).rounded() / 100,
            "miscPerMeal": summary.count > 0 ? ((misc / Double(summary.count)) * 100).rounded() / 100 : 0,
            "approved": false,
            "closedAt": Date().timeIntervalSince1970 * 1000
        ]
        let ok = await model.writeDoc("قفل \(label)" + (allDone ? "" : " (خطوات ناقصة)")) { doc in
            var months = doc["months"] as? [[String: Any]] ?? []
            months.append(month)
            doc["months"] = months
            // roll the balances into the next period
            doc["ob"] = (cash * 100).rounded() / 100
            doc["cash0"] = (cash * 100).rounded() / 100
            let per = (doc["per"] as? Double) ?? 0
            doc["per"] = per + 1
            doc["perStart"] = DayText.today()
            doc["locked"] = true
        }
        if ok { done = [] }
    }
}
