import SwiftUI

/// جرد موجّه: the real engine behind المخزون. One item at a time, a big number pad, and the
/// counted figure committed as an adjustment so the balance becomes what is on the shelf.
struct StocktakeView: View {
    @EnvironmentObject var model: AppModel

    @State private var counted: [String: String] = [:]
    /// آخر نتيجة اتسجلت لكل صنف: الجرد المطابق كان بيسكت، فضمناه يبان مكتوب (١١٠)
    @State private var recorded: [String: String] = [:]
    @State private var search = ""
    /// the line waiting for a yes: a count that moves stock and money is not written on one tap
    @State private var confirming: StockLine?
    @State private var confirmingSource: StocktakeEngine.Source = .store
    @State private var issued: [String: String] = [:]
    @State private var confirmText = ""

    /// The kitchen's shelf, counted on the same visit: a man counting stands in one place, and
    /// splitting it over two screens means he walks away and forgets the second one.
    private var issuedLines: [StockLine] {
        let all = StockEngine.computeIssued(model.doc).lines
        guard !search.isEmpty else { return all }
        return all.filter { $0.name.contains(search) }
    }

    private var lines: [StockLine] {
        let all = StockEngine.compute(model.doc).lines
        guard !search.isEmpty else { return all }
        return all.filter { $0.name.contains(search) }
    }

    var body: some View {
        ScreenList("stocktake.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: StocktakeView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection {
                FieldRow(label: "بحث", text: $search, placeholder: "اسم الصنف")
                    .listRowBackground(Theme.card)
                MoneyLine(label: "قيمة المخزون", value: StockEngine.compute(model.doc).totalValue, bold: true)
                    .listRowBackground(Theme.card)
            }


            KitSection("المخزون (\(lines.count)) — قيمة \(Theme.number(StockEngine.compute(model.doc).totalValue))") {
                if lines.isEmpty {
                    Text("مفيش أصناف. سجّل مشتريات الأول.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(lines) { line in
                        countRow(line, source: .store)
                    }
                }
            }

            KitSection("الصرف (\(issuedLines.count)) — كمية بلا فلوس، البضاعة دي مدفوعة") {
                if issuedLines.isEmpty {
                    Text("مفيش حاجة في الصرف. سجّل صرف من «المخزون» الأول.")
                        .font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(issuedLines) { line in
                        countRow(line, source: .issued)
                    }
                }
            }



            KitSection {
                Text("الجرد بيثبت الفعلي كرصيد: الفرق بيتسجل تسوية على الصنف. أي عجز في الجرد بيتسجّل بتمنه.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .alert("تأكيد الجرد", isPresented: Binding(
            get: { confirming != nil },
            set: { if !$0 { confirming = nil } }
        )) {
            if let line = confirming {
                Button("سجّل") { Task { await commit(line, text: confirmText, source: confirmingSource) } }
            }
            Button("إلغاء", role: .cancel) { confirming = nil }
        } message: {
            Text(confirmMessage)
        }
        .navigationTitle("جرد موجّه")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// One counted line, on either shelf: same row, same field, and the section header says which
    /// shelf it belongs to.
    @ViewBuilder
    private func countRow(_ line: StockLine, source: StocktakeEngine.Source) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(line.name).font(.system(size: 14, weight: .semibold))
                    .foregroundColor(line.isNegative ? Theme.red : Theme.label)
                Spacer()
                Text("\(NumberText.quantity(line.qty)) \(line.unit)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(line.isNegative ? Theme.red : Theme.terra)
                    .environment(\.layoutDirection, .leftToRight)
            }
            HStack(spacing: 8) {
                Text("جرد فعلي").font(.system(size: 11)).foregroundColor(Theme.muted)
                // ٢١٨ — الرصيد فوق الخانة في سطره، والخانة بتقول «العدّ»
                TextField("العدّ", text: binding(line.name, source: source))
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("stocktake.count")
                // borderless: الزرار جوه صف List، والافتراضي بيخلي الصف كله هو اللي بيتلمس
                // فالدوسة مابتنفذش — نفس اللي حصل في زراير التوزيع والتقفيل
                Button("جرد") { ask(line, source: source) }
                    .buttonStyle(.borderless)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.onAction)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Theme.action).clipShape(Capsule())
                Spacer()
                Text(source == .store ? "القيمة \(Theme.number(line.value))" : "بلا فلوس")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .listRowBackground(Theme.card)
    }

    private func binding(_ name: String, source: StocktakeEngine.Source) -> Binding<String> {
        source == .store
            ? Binding(get: { counted[name] ?? "" }, set: { counted[name] = $0 })
            : Binding(get: { issued[name] ?? "" }, set: { issued[name] = $0 })
    }

    private func typed(_ name: String, source: StocktakeEngine.Source) -> String {
        (source == .store ? counted[name] : issued[name]) ?? ""
    }

    /// The count moves stock and money, so it asks first and says what it is about to write: the
    /// difference, and what it costs. One tap used to write both.
    private func ask(_ line: StockLine, source: StocktakeEngine.Source) {
        let text = typed(line.name, source: source)
        // item 44: an empty box is not zero, and text that is not a figure stops here
        let taken = NumberField.read(text).take("عدّ " + line.name, .figure)
        guard taken.figure != nil else { model.error = taken.sentence; return }
        confirming = line
        confirmingSource = source
        confirmText = text
    }

    private var confirmMessage: String {
        guard let line = confirming else { return "" }
        // بالقارئ الواحد: العدّ اللي مش رقم مفهوم مالهاش رسالة تأكيد، ما يتحسبش صفر.
        guard let value = NumberField.read(confirmText).take("عدّ " + line.name, .figure).figure else { return "" }
        return StocktakeEngine.outcome(name: line.name, current: line.qty, unitCost: line.unitCost,
                                       counted: value, period: model.doc.per,
                                       source: confirmingSource)?.message
            ?? "الفعلي زي الدفتري، مفيش فرق يتسجل."
    }

    private func commit(_ line: StockLine, text: String, source: StocktakeEngine.Source) async {
        confirming = nil
        let value = NumberField.read(text).take("عدّ " + line.name, .figure).figure ?? 0
        guard let outcome = StocktakeEngine.outcome(name: line.name, current: line.qty,
                                                    unitCost: line.unitCost, counted: value,
                                                    period: model.doc.per,
                                                    source: source) else {
            clear(line.name, source: source)
            return
        }
        let key = line.name
        _ = await model.writeDoc(outcome.message) { doc in
            // a shortage is the waste row itself: writing an adjustment as well moved the stock twice
            if let waste = outcome.waste {
                var rows = doc["waste"] as? [[String: Any]] ?? []
                rows.append(waste)
                doc["waste"] = rows
            }
            if outcome.adj != 0 {
                // `adj` for the store, `adjI` for the kitchen: each shelf keeps its own count
                var adj = doc[outcome.key] as? [String: Double] ?? [:]
                adj[key] = ((adj[key] ?? 0) + outcome.adj)
                doc[outcome.key] = adj
            }
        }
        clear(line.name, source: source)
    }

    private func clear(_ name: String, source: StocktakeEngine.Source) {
        if source == .store { counted[name] = nil } else { issued[name] = nil }
    }
}
