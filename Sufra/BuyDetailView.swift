import SwiftUI

/// One purchase in full: the numbers the row squeezes into a single line, what was actually paid
/// against it, and the receipt itself. Tapping the row used to do nothing.
struct BuyDetailView: View {
    let buy: Buy
    @Environment(\.dismiss) private var dismiss
    /// الفاتورة الأصلية بالحجم الكامل: السطر فوق كان بيقول «بتتفتح بالدوس على صورتها» والصورة
    /// مالهاش دوسة (١٨٠)
    @State private var showingReceipt = false

    var body: some View {
        NavigationStack {
            List {
                facts
                if !buy.ph.isEmpty {
                    photos
                }
                KitSection {
                    Text("الحذف بالسحب على السطر في «المشتريات». الفاتورة الأصلية بتتفتح بالدوس على صورتها.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .listRowBackground(Color.clear)
                }

            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle(buy.item)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingReceipt) {
                ReceiptGallery(buy: buy)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { dismiss() }
                        .foregroundColor(Theme.terra)
                }
            }
        }
    }

    private var facts: some View {
        KitSection {
            fact("الإجمالي", Theme.number(buy.total))
            fact("الكمية", "\(NumberText.quantity(buy.qty)) \(buy.unit)")
            if buy.qty > 0 {
                // ٢١٤ — نفس اللابل: الرقم سعر الوحدة مش الوحدة نفسها
                fact("سعر الوحدة", Theme.number(buy.total / buy.qty))
            }
            if let cnt = buy.cnt, cnt > 0 {
                fact("بالقطعة", "\(NumberText.quantity(cnt)) قطعة")
            }
            fact("النوع", PurchasesEngine.label(buy))
            if !buy.who.isEmpty {
                fact("المورد", buy.who)
            }
            if !buy.cu.isEmpty {
                fact("من عهدة", buy.cu)
            }
            fact("اتدفع", Theme.number(buy.paid))
            if buy.total - buy.paid > 0.005 {
                fact("الباقي", Theme.number(max(0, buy.total - buy.paid)))
            }
            if !buy.d.isEmpty {
                fact("التاريخ", HomeEngine.dayLabel(buy.d))
            }
            if !buy.by.isEmpty {
                fact("سجّلها", buy.by)
            }
        }

    }

    private var photos: some View {
        KitSection("الفاتورة") {
            ForEach(buy.ph, id: \.self) { id in
                if let img = PhotoStore.image(id) {
                    Button {
                        showingReceipt = true
                    } label: {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("buy.receiptPhoto")
                    .listRowBackground(Theme.card)
                } else {
                    // ٢٢٥ — الصورة اللي اتمسحت كانت بتختفي من غير سطر، فالصف كان بيبان كأن
                    // الفاتورة أصلاً مفيهاش صورة
                    Text(ReceiptStorage.missingPhotoNote)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                        .accessibilityIdentifier("buy.photoMissing")
                        .listRowBackground(Theme.card)
                }
            }
        }

    }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 13)).foregroundColor(Theme.muted)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .environment(\.layoutDirection, .leftToRight)
        }
        .listRowBackground(Theme.card)
    }
}
