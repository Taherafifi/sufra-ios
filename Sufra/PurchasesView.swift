import SwiftUI
import PhotosUI
import UIKit

/// Receipt photos live on this device only, exactly like the web app keeps them
/// in the browser's own storage. The purchase record holds their ids.
enum PhotoStore {
    private static var dir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("receipts", isDirectory: true)
    }

    private static func ensure() {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    static func path(_ id: String) -> URL {
        dir.appendingPathComponent(id).appendingPathExtension("jpg")
    }

    static func save(_ data: Data) -> String? {
        ensure()
        guard let image = UIImage(data: data),
              let small = shrink(image, max: 1600),
              let jpg = small.jpegData(compressionQuality: 0.8)
        else { return nil }
        let id = "ph" + String(UUID().uuidString.prefix(8))
        do {
            try jpg.write(to: path(id), options: .atomic)
            return id
        } catch {
            return nil
        }
    }

    static func image(_ id: String) -> UIImage? {
        UIImage(contentsOfFile: path(id).path)
    }

    static func delete(_ id: String) {
        try? FileManager.default.removeItem(at: path(id))
    }

    private static func shrink(_ image: UIImage, max side: CGFloat) -> UIImage? {
        let w = image.size.width, h = image.size.height
        guard w > 0, h > 0 else { return image }
        let scale = min(1, side / Swift.max(w, h))
        if scale >= 1 { return image }
        let size = CGSize(width: w * scale, height: h * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

struct PurchasesView: View {
    @EnvironmentObject var model: AppModel

    @State private var showForm = false
    @State private var showPrices = false
    @State private var pendingDelete: Buy?
    @State private var gallery: Buy?

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                summarySection
                if let err = model.error {
                    Section {
                        Text(err)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.red)
                            .listRowBackground(Theme.card)
                            .accessibilityIdentifier("buy.error")
                    }
                }
                if model.buyDays.isEmpty {
                    Section {
                        Text("مفيش مشتريات مسجلة. اضغط + وسجّل أول فاتورة.")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                } else {
                    ForEach(model.buyDays, id: \.d) { day in
                        daySection(day)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .accessibilityIdentifier("buy.root")
        }
        .navigationTitle("المشتريات")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    showPrices = true
                } label: {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                }
                .accessibilityIdentifier("buy.prices")
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showForm = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityIdentifier("buy.add")
            }
        }
        .sheet(isPresented: $showForm) {
            BuyFormView()
                .environmentObject(model)
        }
        .sheet(isPresented: $showPrices) {
            PriceHistoryView()
                .environmentObject(model)
        }
        .sheet(item: $gallery) { buy in
            ReceiptGallery(buy: buy)
                .environmentObject(model)
        }
        .confirmationDialog("تحذف المشتريات دي؟", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible) {
            Button("احذف", role: .destructive) {
                if let b = pendingDelete {
                    Task { await model.deleteBuy(b) }
                }
                pendingDelete = nil
            }
            Button("إلغاء", role: .cancel) { pendingDelete = nil }
        }
    }

    private var summarySection: some View {
        Section {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("إجمالي المشتريات").font(.system(size: 12)).foregroundColor(Theme.muted)
                    Text("\(model.doc.buys.count) حركة")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                Spacer()
                Text(Theme.number(model.doc.buys.reduce(0.0) { $0 + $1.total }))
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Theme.terra)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("buy.total")
                Text("جنيه").font(.system(size: 12)).foregroundColor(Theme.muted)
            }
            .padding(.vertical, 6)
            .listRowBackground(Theme.card)
        }
    }

    private func daySection(_ day: BuyDay) -> some View {
        Section {
            ForEach(day.rows, id: \.id) { b in
                row(b)
                    .listRowBackground(Theme.card)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            pendingDelete = b
                        } label: {
                            Label("احذف", systemImage: "trash")
                        }
                    }
            }
        } header: {
            HStack {
                Text(day.d.isEmpty ? "من غير تاريخ" : day.d)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.muted)
                Spacer()
                Text("\(day.rows.count) · \(Theme.number(day.total))")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
    }

    private func row(_ b: Buy) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if let first = b.ph.first, let img = PhotoStore.image(first) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .onTapGesture { gallery = b }
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(b.item).font(.system(size: 15, weight: .semibold))
                    Spacer(minLength: 6)
                    Text(Theme.number(b.total))
                        .font(.system(size: 15, weight: .semibold))
                        .environment(\.layoutDirection, .leftToRight)
                }
                Text(detail(b))
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                if b.paid < b.total - 0.005 {
                    Text("آجل \(Theme.number(b.total - b.paid)) لـ \(b.who)")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.red)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func detail(_ b: Buy) -> String {
        var parts = ["\(Theme.number(b.qty)) \(b.unit)"]
        if let c = b.cnt, c > 0 { parts.append("(\(Theme.number(c)) قطعة)") }
        if b.qty > 0 { parts.append("الوحدة \(Theme.number(b.total / b.qty))") }
        parts.append(PurchasesEngine.label(b))
        if !b.cu.isEmpty { parts.append("من عهدة \(b.cu)") }
        if !b.who.isEmpty { parts.append(b.who) }
        if b.ph.count > 0 { parts.append("فاتورة \(b.ph.count)") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - the form

struct BuyFormView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var draft = BuyDraft()
    @State private var picked: [PhotosPickerItem] = []
    @State private var saving = false

    private struct Choice: Identifiable {
        let id: String
        let label: String
    }

    private let modes = [Choice(id: "c", label: "مدفوع كله"),
                         Choice(id: "d", label: "آجل"),
                         Choice(id: "p", label: "دفعت جزء")]
    private let kinds = [Choice(id: "f", label: "أكل (بيدخل المخزون)"),
                         Choice(id: "m", label: "نثريات بالمتوسط الشهري"),
                         Choice(id: "mm", label: "نثريات على الوجبة"),
                         Choice(id: "gas", label: "أنبوبة غاز")]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("الصنف", text: $draft.item)
                        .accessibilityIdentifier("buy.item")
                    HStack {
                        TextField("الكمية", text: $draft.qty)
                            .keyboardType(.decimalPad)
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityIdentifier("buy.qty")
                        TextField("الوحدة", text: $draft.unit)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("buy.unit")
                    }
                    TextField("عدد القطع (اختياري)", text: $draft.pieces)
                        .keyboardType(.decimalPad)
                        .environment(\.layoutDirection, .leftToRight)
                    TextField("الإجمالي", text: $draft.total)
                        .keyboardType(.decimalPad)
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityIdentifier("buy.totalField")
                    Text(priceHint)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .accessibilityIdentifier("buy.priceHint")
                } header: {
                    Text("الأصناف").font(.system(size: 12, weight: .semibold))
                }

                Section {
                    Picker("الدفع", selection: $draft.mode) {
                        ForEach(modes) { Text($0.label).tag($0.id) }
                    }
                    if draft.mode == "p" {
                        TextField("المبلغ المدفوع", text: $draft.paidPart)
                            .keyboardType(.decimalPad)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    if draft.mode != "d" {
                        Picker("تُدفع من", selection: $draft.custody) {
                            Text("الخزنة").tag("")
                            ForEach(model.custodyNames, id: \.self) { Text("عهدة \($0)").tag($0) }
                        }
                    }
                    if draft.mode != "c" || !draft.who.isEmpty {
                        TextField("اشتريناها من / اللي دفع", text: $draft.who)
                            .accessibilityIdentifier("buy.who")
                    }
                } header: {
                    Text("الدفع").font(.system(size: 12, weight: .semibold))
                }

                Section {
                    Picker("النوع", selection: $draft.kind) {
                        ForEach(kinds) { Text($0.label).tag($0.id) }
                    }
                    TextField("التاريخ", text: $draft.d)
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityIdentifier("buy.date")
                } header: {
                    Text("التصنيف").font(.system(size: 12, weight: .semibold))
                }

                Section {
                    PhotosPicker(selection: $picked, maxSelectionCount: 3, matching: .images) {
                        Label("اختار صور الفاتورة", systemImage: "photo.on.rectangle")
                    }
                    .accessibilityIdentifier("buy.photoPick")
                    if !draft.photos.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(draft.photos, id: \.self) { id in
                                    if let img = PhotoStore.image(id) {
                                        Image(uiImage: img)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 64, height: 64)
                                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    }
                                }
                            }
                        }
                    }
                    Text("الحد ٣ صور للفاتورة، وبتتخزن على الموبايل زي ما الويب بيخزنها في المتصفح.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                } header: {
                    Text("صورة الفاتورة").font(.system(size: 12, weight: .semibold))
                }

                if let err = model.error {
                    Section {
                        Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                    }
                }
            }
            .navigationTitle("مشتريات جديدة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "بيحفظ..." : "سجّل") {
                        Task { await save() }
                    }
                    .disabled(saving)
                    .accessibilityIdentifier("buy.save")
                }
            }
            .onAppear {
                if draft.d.isEmpty { draft.d = model.today }
            }
            .onChange(of: picked) { items in
                Task { await loadPhotos(items) }
            }
        }
    }

    private var priceHint: String {
        let q = draft.num(draft.qty), t = draft.num(draft.total), n = draft.num(draft.pieces)
        guard q > 0, t > 0 else { return "اكتب الكمية والسعر" }
        var text = "سعر الـ\(draft.unit.isEmpty ? "وحدة" : draft.unit): \(Theme.number(t / q))"
        if n > 0 { text += " · سعر القطعة: \(Theme.number(t / n))" }
        let p = draft.paid
        if p < t { text += " · آجل: \(Theme.number(t - p))" }
        return text
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        for item in items {
            guard draft.photos.count < 3 else { break }
            if let data = try? await item.loadTransferable(type: Data.self),
               let id = PhotoStore.save(data) {
                draft.photos.append(id)
            }
        }
        picked = []
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let ok = await model.saveBuy(draft)
        if ok { dismiss() }
    }
}

// MARK: - receipts and prices

struct ReceiptGallery: View {
    let buy: Buy
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(buy.ph, id: \.self) { id in
                            if let img = PhotoStore.image(id) {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            } else {
                                Text("الصورة مش موجودة على الجهاز ده")
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                    }
                    .padding(12)
                }
            }
            .navigationTitle(buy.item)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { dismiss() }
                }
            }
        }
    }
}

struct PriceHistoryView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                List {
                    if model.priceHistory.isEmpty {
                        Text("مفيش مشتريات تحسب منها الأسعار.")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    } else {
                        ForEach(model.priceHistory, id: \.item) { p in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(p.item).font(.system(size: 15, weight: .semibold))
                                    Text(p.unit)
                                        .font(.system(size: 11))
                                        .foregroundColor(Theme.muted)
                                    Spacer()
                                    Text(Theme.number(p.last))
                                        .font(.system(size: 15, weight: .semibold))
                                        .environment(\.layoutDirection, .leftToRight)
                                }
                                Text("أقل \(Theme.number(p.min)) · أعلى \(Theme.number(p.max)) · متوسط \(Theme.number(p.avg))")
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.muted)
                                if !p.cheapestWho.isEmpty {
                                    Text("أرخص مورد: \(p.cheapestWho) (\(Theme.number(p.cheapestPrice)))")
                                        .font(.system(size: 11))
                                        .foregroundColor(Theme.green)
                                }
                            }
                            .listRowBackground(Theme.card)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("تاريخ الأسعار")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { dismiss() }
                }
            }
        }
    }
}
