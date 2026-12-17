import SwiftUI

struct InventoryView: View {
    @EnvironmentObject var model: AppModel
    @State private var opened: StockLine?

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                summary
                items
                if let err = model.error {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(err)
                                .font(.system(size: 13))
                                .foregroundColor(Theme.red)
                            Button("جرّب تاني") {
                                Task { await model.loadInventory() }
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.terra)
                        }
                    }
                }
                Section {
                    Text("الرصيد = اللي اتشترى − اللي اتصرف في الوجبات المسجلة. لو الرصيد الفعلي مختلف، الجرد بيعدّله.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .sheet(item: $opened) { line in
                StockDetailView(line: line, moves: StockEngine.movements(for: line.name, in: model.doc))
            }
            .accessibilityIdentifier("inventory.root")

            if model.loading && model.stock.lines.isEmpty {
                ProgressView().tint(Theme.terra)
            }
        }
        .navigationTitle(model.member?.battalionName ?? "سفرة")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await model.loadInventory() }
                } label: {
                    Label("تحديث المخزون", systemImage: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                }
                .accessibilityIdentifier("inventory.refresh")
            }
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    NavigationLink { StocktakeView() } label: { Label("جرد موجّه", systemImage: "square.and.pencil") }
                    NavigationLink { TrashView() } label: { Label("السلة", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityIdentifier("inventory.more")
            }
        }
    }

    private var summary: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.member?.battalionName ?? "الكتيبة")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(Theme.terra)
                        Text("\(model.member?.displayName ?? "") · \(model.member?.roleArabic ?? "")")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.muted)
                    }
                    Spacer()
                    Text("\(model.stock.lines.count) صنف")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.terra)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Theme.gold.opacity(0.18))
                        .clipShape(Capsule())
                }
                Rectangle().fill(Theme.hairline).frame(height: 1)
                VStack(alignment: .leading, spacing: 4) {
                    Text("إجمالي قيمة المخزون")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Theme.number(model.stock.totalValue))
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityIdentifier("inventory.total")
                        Text("جنيه")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Theme.muted)
                    }
                }
            }
            .padding(.vertical, 6)
            .listRowBackground(Theme.card)
        }
    }

    @ViewBuilder
    private var items: some View {
        if model.stock.lines.isEmpty && !model.loading {
            Section {
                Text("المخزون فاضي. سجّل مشتريات في تبويب «المشتريات».")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            }
        } else {
            Section {
                ForEach(model.stock.lines) { line in
                    row(line)
                        // the line is a total; opening it shows the rows that made it
                        .contentShape(Rectangle())
                        .onTapGesture { opened = line }
                        .listRowBackground(Theme.card)
                }
            } header: {
                Text("المخزون")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.muted)
            }
        }
    }

    private func row(_ line: StockLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(line.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.label)
                if let pieces = line.pieces {
                    Text("\(Theme.number(pieces)) قطعة")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 3) {
                HStack(spacing: 4) {
                    Text(Theme.number(line.qty))
                        .font(.system(size: 15, weight: .semibold))
                        .environment(\.layoutDirection, .leftToRight)
                    Text(line.unit)
                        .font(.system(size: 12))
                }
                .foregroundColor(line.isNegative ? Theme.red : Theme.label)
                Text("\(Theme.number(line.value)) جنيه")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .padding(.vertical, 4)
    }
}
