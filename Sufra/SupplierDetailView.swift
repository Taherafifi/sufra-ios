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
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel

    @State private var renameOpen = false
    @State private var newName = ""
    @State private var deleteOpen = false

    private var archived: Bool { SupplierEngine.isArchived(model.rawDoc, name) }

    private var unpaid: [Buy] {
        doc.buys.filter { $0.who == name && $0.total - $0.paid > 0.005 }
    }
    private var entries: [SupplierDebt] {
        doc.supplierDebts.filter { $0.who == name && $0.amount > 0.005 }
    }
    private var total: Double {
        unpaid.reduce(0.0) { $0 + max(0, $1.total - $1.paid) }
    }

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

                if !unpaid.isEmpty {
                    KitSection("بضاعة ما اتدفعتش") {
                        ForEach(unpaid, id: \.id) { buy in
                            buyRow(buy)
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

                KitSection {
                    Text("السداد من سطر المورد في «الموردين»: زر «سداد» جنب الاسم. الدفعة بتتخصم من أول بضاعة ليه لآخرها.")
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
            Text(Theme.number(max(0, buy.total - buy.paid)))
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.red)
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
