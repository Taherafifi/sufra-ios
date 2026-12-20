import SwiftUI

/// One item's story: every row that added to it or took from it, in date order. The stock list
/// showed a number with no way to ask about it, and «ليه ناقص؟» was the whole reason to open it.
struct StockDetailView: View {
    let line: StockLine
    let moves: [StockMove]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                summary
                KitSection("الحركة") {
                    ForEach(moves) { move in
                        moveRow(move)
                    }
                    Text("الرصيد اللي فوق هو مجموع السطور دي. أي فرق بينه وبين الجرد الفعلي بيظهر في سطر «جرد».")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }

            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(line.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { dismiss() }
                        .foregroundColor(Theme.terra)
                }
            }
        }
    }

    private var summary: some View {
        KitSection {
            HStack {
                Text("الرصيد").font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("\(NumberText.quantity(line.qty)) \(line.unit)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(line.isNegative ? Theme.red : Theme.label)
                    .environment(\.layoutDirection, .leftToRight)
            }
            HStack {
                Text("قيمته").font(.system(size: 12)).foregroundColor(Theme.muted)
                Spacer()
                Text("\(Theme.number(line.value)) جنيه")
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
            }
            // ٢٠٢ — السطر دايمًا موجود: اختفاؤه كان بيخلّي شكل الورقة يتغيّر من غير سبب مكتوب
            HStack {
                Text("بالقطعة").font(.system(size: 12)).foregroundColor(Theme.muted)
                Spacer()
                Text(StockEngine.piecesText(line.pieces))
                    .font(.system(size: 12)).foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("stock.pieces")
            }
        }

        .listRowBackground(Theme.card)
    }

    private func moveRow(_ move: StockMove) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(move.label).font(.system(size: 13, weight: .semibold))
                Text(subtitle(move))
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
            }
            Spacer(minLength: 6)
            Text("\(signed(move.qty)) \(move.unit)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(move.qty < 0 ? Theme.red : Theme.label)
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.vertical, 2)
        .listRowBackground(Theme.card)
    }

    private func subtitle(_ move: StockMove) -> String {
        var parts: [String] = []
        if !move.d.isEmpty { parts.append(HomeEngine.dayLabel(move.d)) }
        if !move.note.isEmpty { parts.append(move.note) }
        if parts.isEmpty { return "من غير تاريخ" }
        return parts.joined(separator: " · ")
    }

    private func signed(_ q: Double) -> String {
        if q < 0 { return NumberText.quantity(q) }
        return "+" + NumberText.quantity(q)
    }
}
