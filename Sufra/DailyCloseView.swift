import SwiftUI

/// تقفيل اليوم: today's cash movement, the drawer total, the balance and the closed
/// days. Pushed from الرئيسية, which carries the day close as its own screen.
/// Same numbers as the web app's vday()/ledgerRows()/cash().
struct DailyCloseView: View {
    @EnvironmentObject var model: AppModel

    private var lines: DayLines { model.todayLines }

    @State private var countText = ""
    @State private var allocation: [String: String] = [:]

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                todaySection
                movementsSection
                closeSection
                balanceSection
                sourcesSection
                closedSection
                if let err = model.error {
                    Section {
                        Text(err)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.red)
                    }
                }
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollDismissesKeyboard(.interactively)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .accessibilityIdentifier("day.root")
        }
        .navigationTitle("تقفيل اليوم")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var todaySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text(model.today.isEmpty ? "اليوم" : model.today)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.muted)
                row("دخل النهارده", "+\(Theme.number(lines.inn))", Theme.green)
                row("خرج النهارده", "−\(Theme.number(lines.out))", Theme.red)
                Rectangle().fill(Theme.hairline).frame(height: 1)
                HStack {
                    Text("الصافي").font(.system(size: 15, weight: .bold))
                    Spacer()
                    Text("\(lines.net < 0 ? "−" : "")\(Theme.number(abs(lines.net)))")
                        .font(.system(size: 17, weight: .bold))
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityIdentifier("day.net")
                }
                .foregroundColor(Theme.label)
                HStack(alignment: .firstTextBaseline) {
                    Text("الكاش في الخزنة دلوقتي").font(.system(size: 13))
                    Spacer()
                    Text(Theme.number(model.drawerCash))
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(Theme.terra)
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityIdentifier("day.cash")
                    Text("جنيه").font(.system(size: 12)).foregroundColor(Theme.muted)
                }
            }
            .padding(.vertical, 6)
            .listRowBackground(Theme.card)
        }
    }

    private func row(_ label: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(label).font(.system(size: 14)).foregroundColor(Theme.label)
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(color)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    private var movementsSection: some View {
        Section {
            if lines.rows.isEmpty {
                Text("مفيش حركة على الخزنة النهارده.")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } else {
                ForEach(Array(lines.rows.suffix(12).reversed().enumerated()), id: \.offset) { _, r in
                    DayMovementRow(title: r.t, time: timeText(r.at), inflow: r.i, outflow: r.o)
                        .listRowBackground(Theme.card)
                }
            }
        } header: {
            Text("حركة اليوم من دفتر الخزنة")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
        }
    }

    private var closedSection: some View {
        Section {
            if model.doc.days.isEmpty {
                Text("لسه ما اتقفلش أي يوم. اقفل يومك من الزرار اللي فوق، وكل يوم تقفله هيتسجل هنا.")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } else {
                ForEach(Array(model.doc.days.prefix(10).enumerated()), id: \.offset) { _, d in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(d.d).font(.system(size: 14, weight: .semibold))
                            Spacer()
                            Text("\(d.net < 0 ? "−" : "")\(Theme.number(abs(d.net)))")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(d.net < 0 ? Theme.red : Theme.green)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        Text(closedDetail(d))
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                    .listRowBackground(Theme.card)
                }
            }
        } header: {
            Text("أيام مقفولة")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.muted)
        }
    }

    private func closedDetail(_ d: DayRecord) -> String {
        var parts = ["دخل \(Theme.number(d.inn))", "خرج \(Theme.number(d.out))", "كاش \(Theme.number(d.cash))"]
        if let cnt = d.cnt {
            let dg = d.dg ?? 0
            if abs(dg) < 0.5 {
                parts.append("مطابق — عدّ \(Theme.number(cnt))")
            } else {
                parts.append("\(dg < 0 ? "عجز" : "زيادة") \(Theme.number(abs(dg))) — عدّ \(Theme.number(cnt))")
            }
        } else {
            parts.append("من غير عدّ")
        }
        return parts.joined(separator: " · ")
    }

    private func timeText(_ at: Double?) -> String {
        guard let at else { return "وقت مش مسجل" }
        let date = Date(timeIntervalSince1970: at / 1000)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}

// MARK: - الميزان والتقفيل

extension DailyCloseView {
    var countValue: Double? {
        let t = countText.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        let normalised = t
            .replacingOccurrences(of: "\u{066B}", with: ".")
            .replacingOccurrences(of: "\u{066C}", with: "")
            .replacingOccurrences(of: ",", with: "")
        return Double(normalised)
    }

    /// What the count is off by against the ledger. Negative means short.
    var deficit: Double {
        guard let c = countValue else { return 0 }
        return ((c - model.drawerCash) * 100).rounded() / 100
    }

    var needsAllocation: Bool { countValue != nil && abs(deficit) >= BalanceEngine.countSlack }

    var allocated: Double {
        allocation.values.reduce(0.0) { $0 + (Double($1) ?? 0) }
    }

    var remaining: Double { (abs(deficit) - allocated).rounded(to: 2) }

    var canClose: Bool { !needsAllocation || abs(remaining) < 0.005 }

    var balanceSection: some View {
        Section {
            ForEach(Array(model.balance.assets.enumerated()), id: \.offset) { _, line in
                balanceRow(line)
            }
            HStack {
                Text("الإجمالي").font(.system(size: 14, weight: .bold))
                Spacer()
                Text(Theme.number(model.balance.assetsTotal))
                    .font(.system(size: 15, weight: .bold))
                    .environment(\.layoutDirection, .leftToRight)
            }
            .listRowBackground(Theme.card2)
        } header: {
            header("الميزان — الأصول")
        }
    }

    var sourcesSection: some View {
        Section {
            ForEach(Array(model.balance.sources.enumerated()), id: \.offset) { _, line in
                balanceRow(line)
            }
            HStack {
                Text("الإجمالي").font(.system(size: 14, weight: .bold))
                Spacer()
                Text(Theme.number(model.balance.sourcesTotal))
                    .font(.system(size: 15, weight: .bold))
                    .environment(\.layoutDirection, .leftToRight)
            }
            .listRowBackground(Theme.card2)

            if abs(model.balance.gap) < 0.5 {
                Text("الأصول والمصادر متساويين")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.green)
                    .listRowBackground(Theme.card)
                    .accessibilityIdentifier("day.balanced")
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text("فرق \(Theme.number(abs(model.balance.gap))) جنيه")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.red)
                    Text("الفرق بين اللي في الإيد واللي المفروض يكون — بيظهر لما العهد أو الهالك مش مسجلين كاملين")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                .listRowBackground(Theme.card)
                .accessibilityIdentifier("day.gap")
            }
        } header: {
            header("الميزان — المصادر")
        }
    }

    func header(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Theme.muted)
    }

    func balanceRow(_ line: BalanceLine) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(line.label)
                .font(.system(size: 13))
                .foregroundColor(Theme.label)
            Spacer(minLength: 8)
            Text(Theme.number(line.value))
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(line.value < 0 ? Theme.red : Theme.label)
                .environment(\.layoutDirection, .leftToRight)
        }
        .listRowBackground(Theme.card)
    }

    var closeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("الفلوس اللي في الخزنة دلوقتي (عدّ — اختياري)")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.muted)
                TextField("سيبها فاضية لو مش عايز تعدّ", text: $countText)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 16))
                    .environment(\.layoutDirection, .leftToRight)
                    .padding(.vertical, 9)
                    .padding(.horizontal, 12)
                    .background(Theme.card2)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityIdentifier("day.count")

                if needsAllocation { allocationBlock }

                Button {
                    Task { await submitClose() }
                } label: {
                    HStack(spacing: 8) {
                        if model.closing { ProgressView().tint(.white) }
                        Text(model.todayRecord == nil ? "اقفل اليوم" : "حدّث تقفيل اليوم")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(canClose ? Theme.terra : Theme.terra.opacity(0.4))
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(!canClose || model.closing)
                .accessibilityIdentifier("day.close")

                if let rec = model.todayRecord {
                    Text(closedSummary(rec))
                        .font(.system(size: 11))
                        .foregroundColor(abs(rec.dg ?? 0) >= 0.5 ? Theme.red : Theme.muted)
                        .accessibilityIdentifier("day.closedSummary")
                }
            }
            .padding(.vertical, 6)
            .listRowBackground(Theme.card)
        } header: {
            header("التقفيل")
        }
    }

    /// The allocation block's two answers, worked out once so the block stays a plain layout.
    private var deficitTitle: String { deficit < 0 ? "عجز" : "زيادة" }
    private var remainingLine: String {
        if abs(remaining) < 0.005 { return "التوزيع مظبوط" }
        return "الباقي \(Theme.number(abs(remaining))) جنيه"
    }
    private var remainingTint: Color { abs(remaining) < 0.005 ? Theme.green : Theme.red }

    var allocationBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(deficitTitle) \(Theme.number(abs(deficit))) جنيه")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Theme.red)
            Text("عدّ \(Theme.number(countValue ?? 0)) والمتوقع \(Theme.number(model.drawerCash))")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)

            HStack(spacing: 12) {
                Button("وزّع بالتساوي") { allocateEvenly() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.terra)
                    .accessibilityIdentifier("day.splitEven")
                Button("كله على الميس") { allocateToMays() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.terra)
                    .accessibilityIdentifier("day.splitMays")
            }

            ForEach(model.allocationNames, id: \.self) { name in
                HStack {
                    Text(name).font(.system(size: 13))
                    Spacer()
                    TextField("0", text: bindingFor(name))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 110)
                        .environment(\.layoutDirection, .leftToRight)
                }
            }

            Text(remainingLine)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(remainingTint)
                .accessibilityIdentifier("day.allocRemaining")
        }
        .padding(10)
        .background(Theme.card2)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    func bindingFor(_ name: String) -> Binding<String> {
        Binding(
            get: { allocation[name] ?? "" },
            set: { allocation[name] = $0 }
        )
    }

    func allocateEvenly() {
        let names = model.allocationNames
        guard !names.isEmpty else { return }
        // whole piastres, and whatever will not divide goes to the last name: «القرش ده عادي
        // اخر واحد ياخده», the same rule every other share in the app follows, so the day
        // close and the closing screen cannot put the same piastre on two different men
        let shares = BooksEngine.piastreShares(abs(deficit), count: names.count)
        allocation = [:]
        for (i, name) in names.enumerated() where i < shares.count {
            allocation[name] = Theme.number(shares[i])
        }
    }

    func allocateToMays() {
        allocation = ["الميس": Theme.number(abs(deficit))]
    }

    func submitClose() async {
        var map: [String: Double] = [:]
        if needsAllocation {
            for (k, v) in allocation {
                if let d = Double(v.replacingOccurrences(of: ",", with: "")), d > 0.005 { map[k] = d }
            }
        }
        await model.closeDay(count: countValue, allocation: map)
        if model.error == nil { countText = ""; allocation = [:] }
    }

    func closedSummary(_ rec: DayRecord) -> String {
        var text: String
        if let cnt = rec.cnt {
            let dg = rec.dg ?? 0
            if abs(dg) < 0.5 {
                text = "مطابق — عدّ \(Theme.number(cnt)) والمتوقع \(Theme.number(rec.exp ?? 0))"
            } else {
                text = "\(dg < 0 ? "عجز" : "زيادة") \(Theme.number(abs(dg))) جنيه — عدّ \(Theme.number(cnt)) والمتوقع \(Theme.number(rec.exp ?? 0))"
            }
        } else {
            text = "اتقفل على كاش الدفتر (\(Theme.number(rec.cash))) من غير عدّ"
        }
        if !rec.by.isEmpty { text += " · بواسطة \(rec.by)" }
        return text
    }
}

extension Double {
    func rounded(to places: Int) -> Double {
        let p = pow(10.0, Double(places))
        return (self * p).rounded() / p
    }
}

/// One movement in the drawer's day: what it was, when, and the figure with its sign.
struct DayMovementRow: View {
    let title: String
    let time: String
    let inflow: Double
    let outflow: Double

    private var isIn: Bool { inflow > 0 }
    private var sign: String { isIn ? "+" : "−" }
    private var amount: Double { isIn ? inflow : outflow }
    private var tint: Color { isIn ? Theme.green : Theme.red }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14)).foregroundColor(Theme.label)
                Text(time).font(.system(size: 11)).foregroundColor(Theme.muted)
            }
            Spacer(minLength: 6)
            Text(sign + Theme.number(amount))
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(tint)
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.vertical, 2)
    }
}
