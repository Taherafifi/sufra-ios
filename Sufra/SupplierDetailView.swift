import SwiftUI

/// Lets `.sheet(item:)` take a supplier name.
struct SupplierTarget: Identifiable {
    let id: String
}

/// A supplier's row is a total. This is what makes the total: the money still owed on each
/// purchase from him, and anything standing in his name as a debt.
struct SupplierDetailView: View {
    let name: String
    let doc: BattalionData
    /// starts the payment on الموردين, where the settle flow lives: the account screen used to send
    /// him back there with a line of text and no button (١٨٤)
    var onSettle: () -> Void = {}
    @Environment(\.dismiss) private var dismiss

    /// every purchase from him, settled or not (١٨٤)
    private var lines: [SupplierAccount.Line] { SupplierAccount.lines(doc, supplier: name) }
    private var purchases: [Buy] { doc.buys.filter { $0.who == name } }
    private var entries: [SupplierDebt] {
        doc.supplierDebts.filter { $0.who == name && $0.amount > 0.005 }
    }
    private var total: Double { SupplierAccount.owed(lines) }
    @State private var detail: Buy?

    var body: some View {
        NavigationStack {
            List {
                KitSection {
                    HStack {
                        Text("المستحق له").font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Text(Theme.number(total))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Theme.red)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }

                .listRowBackground(Theme.card)

                if !lines.isEmpty {
                    KitSection("بضاعته") {
                        ForEach(purchases, id: \.id) { buy in
                            Button {
                                detail = buy
                            } label: {
                                buyRow(buy)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                }

                if !entries.isEmpty {
                    KitSection("قيد في اسمه") {
                        ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                            HStack {
                                Text("قيد مستحق").font(.system(size: 13))
                                Spacer()
                                Text(Theme.number(entry.amount))
                                    .font(.system(size: 13, weight: .semibold))
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            .listRowBackground(Theme.card)
                        }
                    }

                }

                if total > 0.005 {
                    KitSection {
                        SecondaryButton(title: "سداد") { onSettle() }
                            .accessibilityIdentifier("supplier.settle")
                            .listRowBackground(Theme.card)
                    }
                }

                KitSection {
                    Text("الدفعة بتتخصم من أول بضاعة ليه لآخرها.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Color.clear)
                }

            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { dismiss() }
                        .foregroundColor(Theme.terra)
                }
            }
            .sheet(item: $detail) { buy in
                BuyDetailView(buy: buy)
            }
        }
    }

    private func buyRow(_ buy: Buy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(buy.item).font(.system(size: 13, weight: .semibold))
                Text(line(buy))
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
            }
            Spacer(minLength: 6)
            // a settled purchase says so instead of showing a zero (١٨٤)
            Text(buy.total - buy.paid > 0.005
                 ? Theme.number(max(0, buy.total - buy.paid))
                 : "مسدّد")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(buy.total - buy.paid > 0.005 ? Theme.red : Theme.muted)
                .environment(\.layoutDirection, .leftToRight)
        }
        .listRowBackground(Theme.card)
    }

    private func line(_ buy: Buy) -> String {
        var parts: [String] = []
        if !buy.d.isEmpty { parts.append(HomeEngine.dayLabel(buy.d)) }
        parts.append("\(Theme.number(buy.qty)) \(buy.unit)")
        parts.append("إجمالي \(Theme.number(buy.total))")
        if buy.paid > 0.005 { parts.append("اتدفع \(Theme.number(buy.paid))") }
        return parts.joined(separator: " · ")
    }
}
