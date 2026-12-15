import SwiftUI

/// اليومية والتقفيل: today's cash movement, the drawer total and the closed days.
/// Same numbers as the web app's vday()/ledgerRows()/cash().
struct DailyCloseView: View {
    @EnvironmentObject var model: AppModel

    private var lines: DayLines { model.todayLines }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                todaySection
                movementsSection
                closedSection
                if let err = model.error {
                    Section {
                        Text(err)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.red)
                    }
                }
                Section {
                    Text("الميزان وتوزيع العجز لسه مش متنقلين للنسخة النيتف.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .accessibilityIdentifier("day.root")
        }
        .navigationTitle("اليومية")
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
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.t)
                                .font(.system(size: 14))
                                .foregroundColor(Theme.label)
                            Text(timeText(r.at))
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                        Spacer(minLength: 6)
                        Text("\(r.i > 0 ? "+" : "−")\(Theme.number(r.i > 0 ? r.i : r.o))")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(r.i > 0 ? Theme.green : Theme.red)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .padding(.vertical, 2)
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
                Text("لسه ما اتقفلش أي يوم. التقفيل من الشاشة دي جاي في الخطوة الجاية.")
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
