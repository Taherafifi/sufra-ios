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
    @EnvironmentObject private var model: AppModel

    @State private var renameOpen = false
    @State private var newName = ""
    @State private var deleteOpen = false

    private var archived: Bool { SupplierEngine.isArchived(model.rawDoc, name) }

    /// every purchase from him, settled or not (١٨٤)
    private var lines: [SupplierAccount.Line] { SupplierAccount.lines(doc, supplier: name) }
    private var purchases: [Buy] { doc.buys.filter { $0.who == name } }
    private var entries: [SupplierDebt] {
        doc.supplierDebts.filter { $0.who == name && $0.amount > 0.005 }
    }
    /// The whole account, not just the purchases still open: `BalanceEngine` is where the list row
    /// and the closing card get their figure, so the sheet cannot disagree with them.
    private var standing: BalanceEngine.SupplierStanding {
        BalanceEngine.supplierStanding(doc, supplier: name)
    }
    private var total: Double { standing.value }
    @State private var detail: Buy?

    var body: some View {
        NavigationStack {
            List {
                KitSection {
                    HStack {
                        Text(standing.label)
                            .font(.system(size: 14, weight: .semibold))
                            .accessibilityIdentifier("supplier.standingLabel")
                        Spacer()
                        Text(Theme.number(standing.value))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(standing.overpaid ? Theme.gold : Theme.red)
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityIdentifier("supplier.standing")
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
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("قيد مستحق").font(.system(size: 13))
                                    // ١٥١ — القيد بيتكتب بتاريخ؛ لو مفيش تاريخ (صف قديم) مابنكتبش
                                    // واحد من عندنا، السطر بيفضل فاضي
                                    if !entry.d.isEmpty {
                                        Text(HomeEngine.dayLabel(entry.d))
                                            .font(.system(size: 11))
                                            .foregroundColor(Theme.muted)
                                            .environment(\.layoutDirection, .leftToRight)
                                            .accessibilityIdentifier("supplier.debtDate")
                                    }
                                }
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

                // اسم غلط، أو مورد خلاص مفيش تعامل معاه: الاتنين بيتحلّوا من هنا، والقرار في
                // `SupplierEngine` — الشاشة بتعرض اللي المحرك يقوله، مش بتقرر بنفسها.
                KitSection("اسمه وتعريفه") {
                    Button("غيّر الاسم") { renameOpen = true }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                    Button(archived ? "رجّعه للقوايم" : "أرشفه — مش بتتعامل معاه") {
                        Task { archived ? await model.restoreSupplier(name) : await model.archiveSupplier(name) }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
                    Button("امسحه خالص") { deleteOpen = true }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }

            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
            .alert("اسم المورد", isPresented: $renameOpen) {
                TextField("الاسم الجديد", text: $newName)
                Button("غيّر") { Task { await rename() } }
                Button("إلغاء", role: .cancel) { newName = "" }
            } message: {
                Text("الاسم بيتغيّر على كل مشترياته ودفعاته، والمستحق فضله زي ما هو.")
            }
            .alert("تمسح «\(name)»؟", isPresented: $deleteOpen) {
                Button("امسح", role: .destructive) { Task { await delete() } }
                Button("إلغاء", role: .cancel) { }
            } message: {
                Text("المسح للمورد اللي مالوش أي حركات. لو عليه مشتريات أو دفعات، أرشفه بدل ما تمسحه.")
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { dismiss() }
                        .foregroundColor(Theme.terra)
                }
            }
            .sheet(item: $detail) { buy in
                BuyDetailView(buy: buy)
                    // الشاشة بقت بتحذف، والحذف بيقرا الموديل — من غير السطر ده الشيت بيفتح فاضي
                    .environmentObject(model)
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

    private func rename() async {
        let clean = newName.trimmingCharacters(in: .whitespaces)
        newName = ""
        guard !clean.isEmpty else { return }
        if await model.renameSupplier(from: name, to: clean) { dismiss() }
    }

    private func delete() async {
        if await model.deleteSupplier(name) { dismiss() }
    }
}
