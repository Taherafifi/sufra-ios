import SwiftUI

/// المخزون: the maroon card with the value in the stock, the two buttons that act on it, what
/// needs attention, and the items. The panel's page, not a list with a summary card on top.
/// الشيت الوحيد اللي على ليستة المخزون.
///
/// كان فيه اتنين: `.sheet(item: $opened)` لتفاصيل الصنف و`.sheet(isPresented: $showBuyForm)`
/// لفورم الشراء، والاتنين على نفس الليستة. سويفت-يوآي بتحتفظ بواحد لكل حاوية، فالتاني بيضيع
/// لما الأول يتفتح. بقى شيت واحد بمسار واحد (`.line` أو `.buy`) وهوية واحدة لكل مسار.
enum InventorySheet: Identifiable {
    case line(StockLine)
    case buy

    var id: String {
        switch self {
        case .line(let line): return "line:" + line.name
        case .buy: return "buy"
        }
    }
}

/// الشاشات اللي تاب المخزون بيفتحها: القيمة هي اللي بتتزق على مسار التاب، والشاشة مابتقررش
/// هي مين شايل المسار.
enum StockRoute: Hashable {
    case stocktake, suggest, trash
}

struct InventoryView: View {
    @EnvironmentObject var model: AppModel
    @State private var sheet: InventorySheet?

    /// the screen a button opens when no tab owns a path for us. A reference, not a `@State`
    /// optional: the destination closure reads it when it is built, so it cannot push the route
    /// from before the tap (١٦٧).
    @StateObject private var picked = RouteSlot<StockRoute>()
    /// المسار اللي التاب بيملكه. المخزون مابيملكش المسار بنفسه: اللي شايله هو اللي بيدفعه جوّه،
    /// فالدوسة التانية على تاب المخزون بترجّع المسار لأوله والشاشة الجذر فضلة زي ما هي.
    private let tabPath: Binding<[StockRoute]>?
    @State private var showBuyForm = false

    /// التاب هو اللي بيملك المسار فبيتمرر هنا. من غير تاب (تدقيق أو جولة) بيفضل السلوت.
    init(tabPath: Binding<[StockRoute]>? = nil) { self.tabPath = tabPath }

    /// Items drawn down to nothing. The panel's own note asks for the zero row to leave the list
    /// and be named here instead, so the list below holds what is actually in the store.
    private var finished: [StockLine] {
        StockEngine.finished(model.stock.lines)
    }

    private var inStock: [StockLine] {
        model.stock.lines.filter { $0.qty > 0.005 }
    }



    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
                // الشاشة: InventoryView
                if let err = model.error {
                KitSection {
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
                hero
                actions
                attentionSection
                items
                footnote
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .sheet(item: $sheet) { route in
                switch route {
                case .line(let line):
                    StockDetailView(line: line, moves: StockEngine.movements(for: line.name, in: model.doc))
                case .buy:
                    BuyFormView().environmentObject(model)
                }
            }
            // الشاشة بتتفتح بالقيمة على مسار التاب؛ السلوت فضل للحالة اللي مفيش فيها تاب شايلنا
            .navigationDestination(for: StockRoute.self) { destination($0) }
            .navigationDestination(isPresented: Binding(
                get: { picked.isSet },
                set: { if !$0 { picked.clear() } }
            )) {
                if let route = picked.route { destination(route) }
            }
            .accessibilityIdentifier("inventory.root")

            if model.loading && model.stock.lines.isEmpty {
                ProgressView().tint(Theme.terra)
            }
        }
        .navigationTitle("المخزون")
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
                    NavigationLink(value: StockRoute.stocktake) { Label("جرد موجّه", systemImage: "square.and.pencil") }
                    NavigationLink(value: StockRoute.trash) { Label("السلة", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityIdentifier("inventory.more")
            }
        }
    }

    /// الدوسة على زرار شاشة: لو تاب بيملك مسار، الشاشة بتتزق عليه؛ لو مفيش تاب شايلنا، السلوت
    /// بيفتحها جوه الاستاك اللي إحنا فيه.
    private func push(_ route: StockRoute) {
        if let path = tabPath {
            path.wrappedValue.append(route)
        } else {
            picked.put(route)
        }
    }

    @ViewBuilder
    private func destination(_ route: StockRoute) -> some View {
        switch route {
        case .stocktake: StocktakeView()
        case .suggest: SuggestView()
        case .trash: TrashView()
        }
    }

    // MARK: the maroon card

    /// «كتيبة · 103 المالك طاهر» over the figure, then the two counts under it.
    private var hero: some View {
        HeroCard {
            HStack(spacing: 0) {
                Text(battalionLine)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.onPanel.opacity(0.8))
                Spacer(minLength: 0)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Theme.number(model.stock.totalValue))
                    .font(.system(size: 38, weight: .heavy))
                    .foregroundColor(Theme.onPanel)
                    .environment(\.layoutDirection, .leftToRight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityIdentifier("inventory.total")
                Text("جنيه في المخزن")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.gold)
                Spacer(minLength: 0)
            }
            GoldRule(width: nil, height: 1)
            HeroPair(firstCaption: "الأصناف", firstValue: "\(model.stock.lines.count) أصناف",
                     secondCaption: "محتاج انتباه", secondValue: attentionValue)
        }
        .kitRow()
    }

    private var battalionLine: String {
        let name = model.member?.battalionName ?? "الكتيبة"
        let owner = model.member?.displayName ?? ""
        return owner.isEmpty ? name : name + " · المالك " + owner
    }

    private var attentionValue: String {
        if finished.isEmpty { return "مفيش حاجة خلصت" }
        if finished.count == 1 { return "صنف واحد خلص" }
        return "\(finished.count) أصناف خلصوا"
    }

    // MARK: the two buttons

    private var actions: some View {
        HStack(spacing: 8) {
            Button {
                push(.stocktake)
            } label: {
                Text("جرد موجّه")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.onAction)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.action))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("inventory.stocktake")

            Button {
                push(.suggest)
            } label: {
                Text("اقترح وجبة من المخزون")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.terra)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.terra.opacity(0.35), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("inventory.suggest")
        }
        .kitRow()
    }

    // MARK: what needs attention

    @ViewBuilder
    private var attentionSection: some View {
        if !finished.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                QuietHead(title: "محتاج انتباه")
                VStack(alignment: .leading, spacing: 8) {
                    // ١٦٢ — سطر لكل صنف خلص، مش أول واحد بس
                    ForEach(Array(finished.enumerated()), id: \.offset) { _, line in
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.gold)
                            Text(attentionTitle(line))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.label)
                            Spacer(minLength: 0)
                        }
                    }
                    Text("اللي اتصرف منها بيتخصم من الوجبات المسجلة. ضيفها للمشتريات عشان ترجع للمخزن.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        sheet = .buy
                    } label: {
                        Text("ضيفها للمشتريات")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.label)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.gold))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("inventory.addToBuys")
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14).fill(Theme.gold.opacity(0.10)))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Theme.gold.opacity(0.30), lineWidth: 1)
                )
            }
            .kitRow()
        }
    }

    private func attentionTitle(_ line: StockLine) -> String {
        if line.qty < -0.005 {
            return line.name + " ناقصة — " + NumberText.quantity(abs(line.qty)) + " " + line.unit
        }
        return line.name + " خلصت — صفر " + line.unit
    }

    // MARK: the items

    @ViewBuilder
    private var items: some View {
        if inStock.isEmpty && !model.loading {
            EmptyState(line: "المخزون فاضي. سجّل مشتريات في تبويب «المشتريات».")
                .kitRow()
        } else {
            VStack(alignment: .leading, spacing: 8) {
                QuietHead(title: "موجود في المخزن", trailing: "\(inStock.count) أصناف")
                WhiteCard {
                    ForEach(Array(inStock.enumerated()), id: \.offset) { index, line in
                        if index > 0 { Hairline() }
                        row(line)
                            // the line is a total; opening it shows the rows that made it
                            .contentShape(Rectangle())
                            .onTapGesture { sheet = .line(line) }
                            // named by the item, not by position: `StockLine.id` is a fresh UUID on
                            // every build and would name a different row each run
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("inventory.row." + line.name)
                    }
                }
            }
            .kitRow()
        }
    }

    private func row(_ line: StockLine) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text(line.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text("باقي: بيتخصم من استهلاك الوجبات")
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.muted)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.card2))
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 5) {
                HStack(spacing: 4) {
                    Text(NumberText.quantity(line.qty))
                        .font(.system(size: 15, weight: .semibold))
                        .environment(\.layoutDirection, .leftToRight)
                    Text(line.unit)
                        .font(.system(size: 12))
                }
                .foregroundColor(Theme.label)
                Text("\(Theme.number(line.value)) جنيه")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: the footnote

    private var footnote: some View {
        HStack(spacing: 0) {
            Text("الرصيد = اللي اتشترى − اللي اتصرف في الوجبات المسجلة. لو الرصيد الفعلي مختلف، الجرد بيعدّله.")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
            Spacer(minLength: 0)
        }
        .kitRow()
    }
}
