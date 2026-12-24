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

    /// Whether this device can keep a receipt photo at all.
    static var isAvailable: Bool {
        ensure()
        return FileManager.default.isWritableFile(atPath: dir.path)
    }

    static func path(_ id: String) -> URL {
        dir.appendingPathComponent(id).appendingPathExtension("jpg")
    }

    /// قرار طاهر: أصغر حاجة لسه مقروءة. بيبدأ من ١٢٨٠ بكسل وينزل بجودة الصورة خطوة خطوة لحد ما
    /// يدخل تحت السقف، وبعدين يصغّر المقاس لحد ١٠٢٤ — ومابينزلش تحت كده، لأن إيصال مش مقروء أسوأ
    /// من إيصال تقيل.
    static func compress(_ data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let start = CGFloat(ReceiptStorage.startMaxSide)
        let floor = CGFloat(ReceiptStorage.floorMaxSide)
        var out: Data?
        for quality in ReceiptStorage.qualitySteps {
            out = encode(image, maxSide: start, quality: CGFloat(quality))
            if let d = out, d.count <= ReceiptStorage.targetBytes { return d }
        }
        out = encode(image, maxSide: floor, quality: CGFloat(ReceiptStorage.qualitySteps.last ?? 0.40))
        return out
    }

    private static func encode(_ image: UIImage, maxSide: CGFloat, quality: CGFloat) -> Data? {
        guard let small = shrink(image, max: maxSide) else { return nil }
        return small.jpegData(compressionQuality: quality)
    }

    /// Keeps a local copy so the receipt still shows with no connection.
    static func cache(_ jpeg: Data, id: String) {
        ensure()
        try? jpeg.write(to: path(id), options: .atomic)
    }

    static func save(_ data: Data) -> String? {
        guard let jpg = compress(data) else { return nil }
        let id = "ph" + String(UUID().uuidString.prefix(8))
        cache(jpg, id: id)
        return PhotoStore.image(id) == nil ? nil : id
    }

    static func image(_ id: String) -> UIImage? {
        UIImage(contentsOfFile: path(id).path)
    }

    /// Puts the receipt in the phone's photo library, so it survives the 30-day cleanup.
    static func saveToPhotos(_ image: UIImage) {
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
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
    /// سبب رفض الحذف. كان بيتكتب في كارت الخطأ فوق أول الصفحة، واللي واقف على صف تحت ما بيشوفهوش،
    /// فالحذف كان بيبان كأنه «ما اتنفذش» وهو مرفوض بسبب مكتوب في مكان تاني خالص.
    @State private var refusalMessage = ""
    @State private var opened: Buy?
    @State private var gallery: Buy?
    /// the segments over the register: 0 is «الكل», 1 «نقدي», 2 «آجل»
    @State private var payFilter = 0
    /// what he typed in the search pill
    @State private var search = ""

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            list
        }
        .navigationTitle("المشتريات")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) { pricesButton }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) { addButton }
        }
        .sheet(isPresented: $showForm) {
            BuyFormView()
                .environmentObject(model)
        }
        .sheet(isPresented: $showPrices) {
            PriceHistoryView()
                .environmentObject(model)
        }
        // ١٨٠: الشاشة دي كانت `.sheet` رابعة على نفس الـview (الفورم، الأسعار، الفاتورة)،
        // وأربع `.sheet` متتالية على نفس العنصر في SwiftUI بيتخانقوا: اللي بيتفتح واحد بس.
        // الدوسة على الصورة كانت بتعدّل `gallery` ومابيفتحش حاجة. `fullScreenCover` عيلة تانية
        // خالص، فمابتنافسش الشيتات التانية — والصور على أسود أصلًا شاشة كاملة.
        .fullScreenCover(item: $gallery) { buy in
            ReceiptGallery(buy: buy)
                .environmentObject(model)
        }
        .sheet(item: $opened) { buy in
            BuyDetailView(buy: buy)
                .environmentObject(model)
        }
        .confirmationDialog("تحذف المشتريات دي؟", isPresented: deleteAsk, titleVisibility: .visible) {
            deleteButtons
        }
        .alert("الحذف ما اتنفذش", isPresented: Binding(get: { !refusalMessage.isEmpty },
                                                   set: { if !$0 { refusalMessage = "" } })) {
            Button("تمام", role: .cancel) { refusalMessage = "" }
        } message: {
            Text(refusalMessage)
        }
    }

    // MARK: the page

    private var list: some View {
        List {
            heroCard
            errorCard
            expiringCard
            registerCard
        }
        .listStyle(.plain)
        .scrollIndicators(.hidden)
        .tabBarClearance()
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .refreshable { await refreshAll() }
        .task { await model.refreshExpiringReceipts() }
        .accessibilityIdentifier("buy.root")
    }

    private func refreshAll() async {
        await model.loadInventory()
        await model.refreshExpiringReceipts()
        await model.pruneReceipts()
    }

    private var heroCard: some View {
        PurchasesHeroCard(total: totalText, caption: heroCaption,
                          paid: Theme.number(paidTotal), unpaid: Theme.number(unpaidTotal),
                          note: heroNote)
            .kitRow()
    }

    @ViewBuilder
    private var errorCard: some View {
        if let message = model.error {
            StatusCard(.bad, title: "حصلت مشكلة") {
                Text(message).foregroundColor(Theme.red)
            }
            .kitRow()
        }
    }

    @ViewBuilder
    private var expiringCard: some View {
        if !expiringRows.isEmpty {
            ExpiringPhotosCard(photos: expiringRows, onDownload: download)
                .kitRow()
        }
    }

    private var registerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SearchField(text: $search, placeholder: "دوّر على صنف أو فاتورة...")
                .accessibilityIdentifier("buy.search")
            PaySegments(selection: $payFilter)
            registerBody
        }
        .kitRow()
    }

    @ViewBuilder
    private var registerBody: some View {
        if ListState.showsLoading(isLoading: model.loading, isEmpty: model.buyDays.isEmpty) {
            LoadingRow()
        } else if model.buyDays.isEmpty {
            EmptyState(line: "مفيش مشتريات مسجلة. اضغط + وسجّل أول فاتورة.")
        } else if shownDays.isEmpty {
            EmptyState(line: "مفيش مشتريات بالفلتر ده.")
        } else {
            dayList
        }
    }

    private var dayList: some View {
        ForEach(shownDays, id: \.d) { day in
            PurchaseDayGroup(day: day,
                            note: { detail(for: $0) },
                            due: { dueLine(for: $0) },
                            onOpen: { opened = $0 },
                            onDelete: { pendingDelete = $0 },
                            onPhoto: { gallery = $0 })
        }
    }

    // MARK: the toolbar

    private var pricesButton: some View {
        Button {
            showPrices = true
        } label: {
            Image(systemName: "chart.line.uptrend.xyaxis")
        }
        .accessibilityIdentifier("buy.prices")
    }

    private var addButton: some View {
        Button {
            showForm = true
        } label: {
            Image(systemName: "plus")
        }
        .accessibilityIdentifier("buy.add")
    }

    private var deleteAsk: Binding<Bool> {
        Binding(get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } })
    }

    @ViewBuilder
    private var deleteButtons: some View {
        // the row is carried by the button itself: the dialog clears `pendingDelete` as it closes, so
        // a button that read it afterwards always found nothing and the delete never ran
        if let buy = pendingDelete {
            Button("احذف", role: .destructive) { confirmDelete(buy) }
        }
        Button("إلغاء", role: .cancel) { pendingDelete = nil }
    }

    private func confirmDelete(_ buy: Buy) {
        pendingDelete = nil
        Task {
            await model.deleteBuy(buy)
            // الرفض بيتقال هنا، على نفس الشاشة اللي اتداس فيها — مش في كارت فوق
            if let why = model.error, !why.isEmpty { refusalMessage = why }
        }
    }

    // MARK: the figures

    /// What is still owed on the book, and what has been paid against it.
    private var unpaidTotal: Double {
        model.doc.buys.reduce(0.0) { $0 + max(0, $1.total - max(0, $1.paid)) }
    }

    private var paidTotal: Double {
        model.doc.buys.reduce(0.0) { $0 + min($1.total, max(0, $1.paid)) }
    }

    private var heroCaption: String {
        let n = model.doc.buys.count
        let word = n == 1 ? "حركة واحدة" : "\(n) حركات"
        return "إجمالي المشتريات المسجلة · " + word
    }

    private var periodTotal: Double {
        model.doc.buys.filter { $0.per == model.doc.per }.reduce(0.0) { $0 + $1.total }
    }

    private var allPurchasesTotal: Double {
        model.doc.buys.reduce(0.0) { $0 + $1.total }
    }

    private var hasOlderPeriods: Bool {
        model.doc.buys.contains { $0.per != model.doc.per }
    }

    private var totalText: String {
        Theme.number(allPurchasesTotal)
    }

    /// The sentence under the figures, only when the document carries older periods: it says which
    /// of the two figures the big one is.
    private var heroNote: String? {
        guard hasOlderPeriods else { return nil }
        return "الرقم الكبير لكل المشتريات على الدفتر. الفترة الحالية لوحدها " + Theme.number(periodTotal) + " جنيه."
    }

    /// The register under the chips: every day on the document, or only the rows that belong to
    /// the document's own period. A day's head total is the total of the rows it is showing, so a
    /// filtered day never prints a figure from a row it has hidden.
    private var shownDays: [BuyDay] {
        let q = search.trimmingCharacters(in: .whitespaces)
        return model.buyDays.compactMap { day in
            var rows = day.rows
            if payFilter == 1 { rows = rows.filter { $0.paid >= $0.total - 0.005 } }
            if payFilter == 2 { rows = rows.filter { $0.paid < $0.total - 0.005 } }
            if !q.isEmpty {
                rows = rows.filter {
                    $0.item.localizedCaseInsensitiveContains(q)
                        || $0.who.localizedCaseInsensitiveContains(q)
                }
            }
            guard !rows.isEmpty else { return nil }
            return BuyDay(d: day.d, rows: rows,
                          total: PurchasesEngine.rd(rows.reduce(0.0) { $0 + $1.total }))
        }
    }

    // MARK: the receipt photos

    private var expiringRows: [ExpiringPhoto] {
        var rows: [ExpiringPhoto] = []
        for photo in model.expiringReceipts {
            rows.append(ExpiringPhoto(id: photo.id, title: title(forPhoto: photo.id)))
        }
        return rows
    }

    private func title(forPhoto id: String) -> String {
        "صورة فاتورة " + buyName(id) + " هتتمسح خلال 24 ساعة"
    }

    private func buyName(_ photoID: String) -> String {
        for buy in model.doc.buys where buy.ph.contains(photoID) {
            return buy.item + " · " + HomeEngine.dayLabel(buy.d)
        }
        return "فاتورة"
    }

    private func download(_ id: String) {
        Task { await savePhoto(id) }
    }

    private func savePhoto(_ id: String) async {
        guard let data = await model.downloadReceipt(id), let image = UIImage(data: data) else {
            model.error = "مقدرتش أنزّل الصورة."
            return
        }
        PhotoStore.saveToPhotos(image)
        model.error = "الصورة اتحفظت في صورك."
    }

    // MARK: the words on a row

    /// The remainder, and only when it is that row's own. The figure stored on the row is what was
    /// unpaid the day it was saved and nothing updates it when the rest is paid later — so the line
    /// went on saying «آجل 1000» while every other screen said 400. The live debt is the right number
    /// only when it can belong to no other row: one open purchase from this supplier in this period and
    /// nothing owed to him from before. With two open purchases the supplier's total is true of the
    /// supplier and false of the row he is reading, so the row names the screen that holds the one
    /// true total instead of printing a figure that is not its own.
    private func dueLine(for buy: Buy) -> String? {
        guard !buy.who.isEmpty, buy.paid < buy.total - 0.005 else { return nil }
        let owed = BalanceEngine.debts(model.doc)[buy.who] ?? 0
        guard owed > 0.005 else { return nil }
        let open = model.doc.buys.filter {
            $0.who == buy.who && $0.per == buy.per && $0.paid < $0.total - 0.005
        }
        let opening = model.doc.supplierDebts.contains { $0.who == buy.who && $0.amount > 0.005 }
        if open.count == 1 && !opening {
            return "آجل " + Theme.number(owed) + " لـ " + buy.who
        }
        return "آجل — التفاصيل في الموردين · " + buy.who
    }

    private func detail(for buy: Buy) -> String {
        var parts = ["\(NumberText.quantity(buy.qty)) \(buy.unit)"]
        if let count = buy.cnt, count > 0 { parts.append("(\(NumberText.quantity(count)) قطعة)") }
        // ٢١٤ — «الوحدة» كانت بتطلع رقم، فبتتقرا كأنها وحدة القياس. الرقم ده سعر الوحدة.
        if buy.qty > 0 { parts.append("سعر الوحدة \(Theme.number(buy.total / buy.qty))") }
        parts.append(PurchasesEngine.label(buy))
        if !buy.cu.isEmpty { parts.append("من عهدة \(buy.cu)") }
        if !buy.who.isEmpty { parts.append(buy.who) }
        if buy.ph.count > 0 { parts.append("فاتورة \(buy.ph.count)") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - the pieces

/// The maroon card: every purchase on the document as the big figure, the count and the period's
/// own figure beside it, and the sentence that separates the two when the book has older periods.
private struct PurchasesHeroCard: View {
    let total: String
    let caption: String
    let paid: String
    let unpaid: String
    let note: String?

    var body: some View {
        HeroCard {
            HStack(spacing: 0) {
                Text(caption)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.onPanel.opacity(0.8))
                Spacer(minLength: 0)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(total)
                    .font(.system(size: 38, weight: .heavy))
                    .foregroundColor(Theme.onPanel)
                    .environment(\.layoutDirection, .leftToRight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityIdentifier("buy.total")
                Text("جنيه")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.gold)
                Spacer(minLength: 0)
            }
            GoldRule(width: nil, height: 1)
            HeroPair(firstCaption: "اللي ما اتدفعش", firstValue: unpaid,
                     secondCaption: "اللي اتدفع", secondValue: paid,
                     firstTint: Theme.onPanel, secondTint: Theme.green)
            if let note {
                HeroNote(text: note)
            }
        }
    }
}

/// The three ways to read the register: everything, what was paid on the spot, what is owed.
private struct PaySegments: View {
    @Binding var selection: Int
    private let tabs = ["الكل", "نقدي", "آجل"]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs.indices, id: \.self) { index in
                Button {
                    selection = index
                } label: {
                    Text(tabs[index])
                        .font(.system(size: 13, weight: selection == index ? .semibold : .regular))
                        .foregroundColor(selection == index ? Theme.label : Theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(selection == index ? Theme.card : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card2))
        .accessibilityIdentifier("buy.period")
    }
}

/// One receipt photo that is about to be cleaned off the server, with its line already written.
private struct ExpiringPhoto: Identifiable {
    let id: String
    let title: String
}

private struct ExpiringPhotosCard: View {
    let photos: [ExpiringPhoto]
    let onDownload: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHead(title: "صور على وشك المسح", tint: Theme.red, trailing: countText)
            WhiteCard { rows }
        }
    }

    private var countText: String {
        "\(photos.count)"
    }

    private var rows: some View {
        let last = photos.count - 1
        return ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
            ExpiringPhotoRow(photo: photo, last: index == last, onDownload: onDownload)
        }
    }
}

private struct ExpiringPhotoRow: View {
    let photo: ExpiringPhoto
    let last: Bool
    let onDownload: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            title
            hint
            downloadButton
            if !last { divider }
        }
        .padding(.vertical, 6)
    }

    private var title: some View {
        Text(photo.title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(Theme.red)
    }

    private var hint: some View {
        Text("عدّت 30 يوم على رفعها. نزّلها على تليفونك لو محتاجها.")
            .font(.system(size: 11))
            .foregroundColor(Theme.muted)
    }

    private var downloadButton: some View {
        Button {
            onDownload(photo.id)
        } label: {
            Label("نزّلها على التليفون", systemImage: "arrow.down.circle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.terra)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("buy.download." + photo.id)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }
}

/// One day of the register: its date and its total on the head, then that day's purchases.
/// One day of the register: a quiet line carrying the day and its total, then one card per
/// purchase, the way the panel draws it.
private struct PurchaseDayGroup: View {
    let day: BuyDay
    let note: (Buy) -> String
    let due: (Buy) -> String?
    let onOpen: (Buy) -> Void
    let onDelete: (Buy) -> Void
    let onPhoto: (Buy) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            head
            ForEach(day.rows) { buy in
                PurchaseCard(buy: buy,
                             note: note(buy),
                             due: due(buy),
                             thumbnail: thumbnail(for: buy),
                             onOpen: onOpen,
                             onDelete: onDelete,
                             onPhoto: onPhoto)
                    // the row is reachable by name: `contain` keeps the buttons inside it
                    // individually addressable while the card itself gets the identifier
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("buy.row." + buy.id)
            }
        }
    }

    /// «الأربعاء ٩ ديسمبر» on the right, and what the day comes to in a quiet line on the left.
    private var head: some View {
        HStack(spacing: 6) {
            Text(HomeEngine.dayLabel(day.d))
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.label)
            Spacer(minLength: 6)
            Text(summary)
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
        }
    }

    private var summary: String {
        let word = day.rows.count == 1 ? "حركة واحدة" : "\(day.rows.count) حركات"
        return word + " · مجموع اليوم " + Theme.number(day.total) + " جنيه"
    }

    private func thumbnail(for buy: Buy) -> UIImage? {
        guard let first = buy.ph.first else { return nil }
        return PhotoStore.image(first)
    }
}

/// One purchase as its own card: the item and its line, the state chip beside the figure, and the
/// amber band under it when part of it is still owed.
private struct PurchaseCard: View {
    let buy: Buy
    let note: String
    let due: String?
    let thumbnail: UIImage?
    let onOpen: (Buy) -> Void
    let onDelete: (Buy) -> Void
    let onPhoto: (Buy) -> Void

    private var paid: Bool { buy.paid >= buy.total - 0.005 }
    private var state: String { paid ? "مدفوع" : "آجل" }
    private var stateTint: Color { paid ? Theme.green : Theme.gold }

    var body: some View {
        WhiteCard {
            HStack(alignment: .top, spacing: 10) {
                if let thumbnail {
                    // زرار مش onTapGesture: الكارت كله بيدوس على التفاصيل، فالدوسة على الصورة
                    // كانت بتت swallowed وتفتح التفاصيل بدل الفاتورة (١٨٠)
                    Button { onPhoto(buy) } label: {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    // borderless: الكارت كله بيتداس، وصورة جواه زرار تاني — plain كان بيخلي
                    // الكارت ياخد اللمسة (١٨٠)
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("buy.photoThumb")
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(buy.item)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.label)
                    Text(note)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                Spacer(minLength: 6)
            }

            HStack(spacing: 6) {
                Chip(state, tint: stateTint)
                if let kind = buy.k, !kind.isEmpty {
                    Chip(kind, tint: Theme.terra)
                }
                Spacer(minLength: 6)
                Text(Theme.number(buy.total))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.label)
                    .environment(\.layoutDirection, .leftToRight)
                Text("جنيه")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                // زر حذف ظاهر: السحب مابيشتغلش على كارت جوّه صف List، والضغط الطويل مش واضح
                Button { onDelete(buy) } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.muted)
                        .frame(width: 30, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("buy.row.delete")
            }

            if let due {
                DueBand(text: due)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { onOpen(buy) }
        .contextMenu {
            Button(role: .destructive) {
                onDelete(buy)
            } label: {
                Label("احذف", systemImage: "trash")
            }
        }
    }
}

/// The amber band under a purchase that is not fully paid: who it is owed to and how much.
private struct DueBand: View {
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Text("•")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(Theme.gold)
            Text(text)
                .font(.system(size: 11))
                .foregroundColor(Theme.label)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.gold.opacity(0.12)))
    }
}

/// The unit as a choice: the eight the web app offers, the row's own unit kept when it is one of the
/// older names — an old row must still read and still count — and one way out for a unit nobody
/// thought of, which is typed once and then lives on the row like any other.
struct UnitPicker: View {
    @Binding var unit: String
    @State private var typing = false

    /// The one list, from Units: a unit added there is offered here without a second edit.
    private let known = Units.all

    var body: some View {
        Group {
            if typing || (!unit.isEmpty && !known.contains(unit)) {
                TextField("الوحدة", text: $unit)
                    .multilineTextAlignment(.trailing)
            } else {
                Menu {
                    ForEach(known, id: \.self) { u in
                        Button(u) {
                            unit = u
                            typing = false
                        }
                    }
                    Button("وحدة تانية (اكتبها)") { typing = true }
                } label: {
                    HStack(spacing: 6) {
                        Text(unit.isEmpty ? "اختار الوحدة" : unit)
                            .font(.system(size: 14))
                            .foregroundColor(unit.isEmpty ? Theme.muted : Theme.label)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    }
                }
                .accessibilityIdentifier("purchase.unitPicker")
            }
        }
    }
}

// MARK: - the form

struct BuyFormView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var draft = BuyDraft()
    @State private var picked: [PhotosPickerItem] = []
    @State private var saving = false
    @State private var uploading = false
    /// كلام الرفع حال الفورم نفسه: `model.error` بيتفضّى في `.onAppear`، فالرسالة كانت بتختفي
    /// لما الكاميرا تقفل أو الرفع يفشل (١٤٨)
    @State private var uploadNote = ""

    /// the camera sheet, and what to say when it cannot open
    @State private var shooting = false
    @State private var cameraNote = ""
    @State private var cameraSettings = false

    @State private var sentence = ""

    /// The mic beside the sentence box: the words land in the field and the parse runs on them when
    /// the sentence is finished. Typing works without ever touching it.
    @StateObject private var voice = VoiceInput()

    /// What the sentence reader filled in, shown so nothing lands in the form unseen.
    @State private var sentenceNote = ""

    /// Speaking the sentence: what is heard goes into the field as he talks, and when he stops the
    /// parse runs on it — the same order the web app's «اتكلم» button uses.
    private func toggleVoice() {
        if voice.listening {
            voice.stop()
            return
        }
        voice.start(onWords: { words in
            sentence = words
        }, onDone: { words in
            sentence = words
            applySentence()
        })
    }

    /// Reads «اشتريت خمسة كيلو طماطم بخمسين جنيه» into the form. Only the fields it is sure
    /// about are touched, and the note says what it took.
    private func applySentence() {
        guard let parsed = SentenceParser.parse(sentence) else {
            sentenceNote = "مقدرتش أقرا الجملة. اكتب الصنف والكمية والسعر."
            return
        }
        if !parsed.item.isEmpty { draft.item = parsed.item }
        if parsed.qty > 0 { draft.qty = NumberText.quantity(parsed.qty) }
        if !parsed.unit.isEmpty { draft.unit = parsed.unit }
        if parsed.total > 0 { draft.total = Theme.number(parsed.total) }
        sentenceNote = "الصنف \(parsed.item) · \(NumberText.quantity(parsed.qty)) \(parsed.unit) · \(Theme.number(parsed.total)) جنيه"
    }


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
                // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
                // الشاشة: Choice
                if let err = model.error {
                KitSection {
                Text(err).font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.red)
                .accessibilityIdentifier("buy.error")
                }
                
                }
                // the reason a save was refused goes where the eye already is — «سجّل» sits in the
                // toolbar above this form, and the same line at the bottom of a long form was a button
                // that did nothing as far as the man pressing it could tell
                if !uploadNote.isEmpty {
                    KitSection {
                        Text(uploadNote).font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.terra)
                            .accessibilityIdentifier("buy.uploadNote")
                    }
                }
                KitSection("الأصناف") {
                    HStack(spacing: 8) {
                        TextField("اشتريت خمسة كيلو طماطم بخمسين جنيه", text: $sentence)
                            .font(.system(size: 12))
                            .accessibilityIdentifier("purchase.sentence")
                        Button("حلّل الجملة") { applySentence() }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.terra)
                            .disabled(sentence.trimmingCharacters(in: .whitespaces).isEmpty)
                        Button { toggleVoice() } label: {
                            Image(systemName: voice.listening ? "mic.fill" : "mic")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(voice.listening ? Theme.red : Theme.terra)
                        }
                        .buttonStyle(.plain)
                        .disabled(!voice.available)
                        .accessibilityIdentifier("purchase.mic")
                    }
                    if !voice.problem.isEmpty {
                        Text(voice.problem)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.red)
                    }
                    if !sentenceNote.isEmpty {
                        Text(sentenceNote)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                    HStack {
                        TextField("الصنف", text: $draft.item)
                        // the store's names offered as a choice, and the field still open for a name
                        // that is new — a purchase is the only way an item enters the store
                        Menu {
                            let known = ItemNames.foodOptions(model.doc) + ItemNames.issuedOptions(model.doc)
                            if known.isEmpty {
                                Text("المخزن فاضي — الصنف الجديد ده أول واحد.")
                            }
                            ForEach(known, id: \.name) { row in
                                Button(row.label) { draft.item = row.name }
                            }
                        } label: {
                            Image(systemName: "list.bullet")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.terra)
                        }
                        .accessibilityIdentifier("purchase.itemList")
                    }
                        .accessibilityIdentifier("buy.item")
                    HStack {
                        TextField("الكمية", text: $draft.qty)
                            .keyboardType(.decimalPad)
                            .accessibilityIdentifier("buy.qty")
                        UnitPicker(unit: $draft.unit)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("buy.unit")
                    }
                    TextField("عدد القطع (اختياري)", text: $draft.pieces)
                        .keyboardType(.decimalPad)
                    TextField("الإجمالي", text: $draft.total)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("buy.totalField")
                    Text(priceHint)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .accessibilityIdentifier("buy.priceHint")
                }


                KitSection("الدفع") {
                    // ٢٨٩د — الصف كله بيتداس. الـPicker الأصلي في iOS 26 كان الـAX frame بتاعه
                    // ٣٠٢ نقطة والقيمة في أول ٨٦ نقطة منه، ودوسة في النص **ما فتحتش القايمة**
                    // (#411 · #413 · #414: ٨ فريمات فيديو متطابقة، وصفر عنصر قايمة في الـhierarchy)،
                    // و`contentShape` على الـPicker ما غيّرش حاجة. فالصف بقى `Menu` بـlabel بعرض
                    // الصف: الـlabel هو الزرار نفسه، فأي دوسة جواه بتفتح القايمة.
                    Menu {
                        ForEach(modes) { mode in
                            // معرّف فريد: «آجل» و«مدفوع كله» أسماء بتتكرر (فلتر السجل فوق)،
                            // والدوسة بالنص بتلاقي أكتر من عنصر (#422).
                            Button(mode.label) { draft.mode = mode.id }
                                .accessibilityIdentifier("buy.mode." + mode.id)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text("الدفع").foregroundColor(Theme.label)
                            Spacer(minLength: 0)
                            Text(modes.first { $0.id == draft.mode }?.label ?? "")
                                .foregroundColor(Theme.label)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Theme.muted)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    // الـpicker بيتداس من التست، ومحتاج اسمه: «آجل» في القايمة المنسدلة نفسها
                    // موجود في فلتر السجل برضه، فمن غير اسم هنا التست بيدوس على الفلتر اللي ورا الشيت
                    .accessibilityIdentifier("buy.payMode")
                    if draft.mode == "p" {
                        TextField("المبلغ المدفوع", text: $draft.paidPart)
                            .keyboardType(.decimalPad)
                    }
                    if draft.mode != "d" {
                        Picker("تُدفع من", selection: $draft.custody) {
                            Text("الخزنة").tag("")
                            ForEach(model.custodyNames, id: \.self) { Text("عهدة \($0)").tag($0) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    if draft.mode != "c" || !draft.who.isEmpty {
                        TextField("اشتريناها من / اللي دفع", text: $draft.who)
                            .accessibilityIdentifier("buy.who")
                            .accessibilityIdentifier("buy.who")
                    }
                }


                KitSection("التصنيف") {
                    Picker("النوع", selection: $draft.kind) {
                        ForEach(kinds) { Text($0.label).tag($0.id) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    DayField(label: "التاريخ", day: $draft.d, id: "buy.date")
                    if draft.kind == "gas" {
                        NavigationLink { GasView() } label: {
                            Text("افتح شاشة الغاز").font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.terra)
                        }
                        .accessibilityIdentifier("buy.openGas")
                        Text("التوزيع على الوجبات بيتم من شاشة الغاز: هي اللي بتخصم من الأنبوبة وتحسب نصيب كل اللي أكل.")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                    }
                }


                KitSection("صورة الفاتورة") {
                    PhotosPicker(selection: $picked, maxSelectionCount: 3, matching: .images) {
                        Label("اختار صور الفاتورة", systemImage: "photo.on.rectangle")
                    }
                    .accessibilityIdentifier("buy.photoPick")
                    Button {
                        Task { await openCamera() }
                    } label: {
                        Label("صوّر الفاتورة", systemImage: "camera")
                    }
                    .disabled(uploading || saving || draft.photos.count >= ReceiptStorage.maxPhotos)
                    .accessibilityIdentifier("buy.photoShoot")
                    if !cameraNote.isEmpty {
                        Text(cameraNote)
                            .font(.system(size: 11)).foregroundColor(Theme.red)
                        if cameraSettings {
                            Button("افتح إعدادات الجهاز") { openSettings() }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.terra)
                                .accessibilityIdentifier("buy.cameraSettings")
                        }
                    }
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
                    Text("الحد 3 صور للفاتورة، وبتتخزن على الموبايل زي ما الويب بيخزنها في المتصفح.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }


            }
            .keyboardDone()
            .scrollDismissesKeyboard(.interactively)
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
                // اليوم بيتحسب وقت الفتح من الساعة نفسها، مش من قيمة محفوظة من الفتح
                if draft.d.isEmpty { draft.d = BooksTime.today() }
            }
            .onChange(of: picked) { items in
                Task { await loadPhotos(items) }
            }
            .sheet(isPresented: $shooting) {
                CameraPicker { image in
                    shooting = false
                    Task { await takePhoto(image) }
                } onCancel: {
                    shooting = false
                }
                .ignoresSafeArea()
            }
        }
            // the save error belongs to the attempt, not to the screen behind the sheet: it goes
            // when the sheet goes, and a fresh sheet never opens on the last one's failure
            .onAppear { model.error = nil }
            .onDisappear { model.error = nil }
    }

    private var priceHint: String {
        let q = draft.num(draft.qty), t = draft.num(draft.total), n = draft.num(draft.pieces)
        guard q > 0, t > 0 else { return "اكتب الكمية والسعر" }
        var text = "سعر الـ\(draft.unit.isEmpty ? "وحدة" : draft.unit): \(Theme.number(t / q))"
        if n > 0 { text += " · سعر القطعة الواحدة: \(Theme.number(t / n))" }
        let p = draft.paid
        if p < t { text += " · آجل: \(Theme.number(t - p))" }
        return text
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        uploading = true
        defer { uploading = false }
        // ١٥٩: صورة مش مقروءة كانت بتتخطى ساكتة، فاللي رفع خمس صور فاكر إن الخمسة راحوا.
        var unread = 0
        for item in items {
            guard draft.photos.count < ReceiptStorage.maxPhotos else { break }
            guard let data = try? await item.loadTransferable(type: Data.self) else {
                unread += 1
                continue
            }
            // the photo goes to the battalion's folder so the deputies see it too
            let uploaded = await model.uploadReceipt(data)
            if let id = uploaded {
                draft.photos.append(id)
                uploadNote = ""
            } else {
                // no connection: keep it on the phone, and the line saying so stays on the form
                let kept = PhotoStore.save(data)
                if let id = kept { draft.photos.append(id) }
                uploadNote = UploadNote.after(uploaded: false, keptOnPhone: kept != nil,
                                              serverSaid: model.error)
                model.error = nil
            }
        }
        if unread > 0 {
            let line = String(unread) + " صورة ما اتقريتش من المكتبة، وما اترفعتش. جرّب تختارها تاني."
            uploadNote = uploadNote.isEmpty ? line : uploadNote + "\n" + line
        }
        picked = []
    }

    /// «صوّر الفاتورة»: the camera, or the reason it cannot open and the way to fix it. A refusal
    /// is never silent — either the shot is in the form or he is told why it is not.
    private func openCamera() async {
        cameraNote = ""
        cameraSettings = false
        guard draft.photos.count < ReceiptStorage.maxPhotos else {
            cameraNote = CameraAccess.limitNote
            return
        }
        let status = CameraAccess.status(hasCamera: CameraPermission.hasCamera,
                                         permission: CameraPermission.current)
        switch status {
        case .ready:
            shooting = true
        case .askPermission:
            if await CameraPermission.request() {
                shooting = true
            } else {
                cameraNote = CameraAccess.deniedNote
                cameraSettings = true
            }
        case .denied:
            cameraNote = CameraAccess.deniedNote
            cameraSettings = true
        case .unavailable:
            cameraNote = CameraAccess.unavailableNote
        }
    }

    /// The shot takes the same route a picked photo takes: the battalion's folder first, and the
    /// phone alone when there is no connection.
    private func takePhoto(_ image: UIImage) async {
        guard draft.photos.count < ReceiptStorage.maxPhotos else { return }
        guard let data = image.jpegData(compressionQuality: 0.9) else {
            cameraNote = CameraAccess.failedNote
            return
        }
        uploading = true
        defer { uploading = false }
        if let id = await model.uploadReceipt(data) {
            draft.photos.append(id)
            uploadNote = ""
        } else {
            let kept = PhotoStore.save(data)
            if let id = kept { draft.photos.append(id) }
            uploadNote = UploadNote.after(uploaded: false, keptOnPhone: kept != nil,
                                          serverSaid: model.error)
            model.error = nil
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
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
                ScrollView(.vertical, showsIndicators: false) {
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
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        for id in buy.ph {
                            if let img = PhotoStore.image(id) { PhotoStore.saveToPhotos(img) }
                        }
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                    .accessibilityIdentifier("buy.savePhotos")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { dismiss() }
                }
            }
        }
    }
}

/// The price list itself, so it can be pushed from الرئيسية as well as shown
/// in a sheet (a sheet needs its own navigation stack, a push must not add one).
struct PriceHistoryList: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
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
                                if p.skipped > 0 {
                                    Text("الأرقام دي على \(Theme.number(Double(p.skipped))) مشتريات بوحدة تانية مش بتتحول لـ\(p.unit) — مش داخلة في الحساب.")
                                        .font(.system(size: 11))
                                        .foregroundColor(Theme.muted)
                                }
                            }
                            .listRowBackground(Theme.card)
                        }
                    }
                }
                .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
                .scrollContentBackground(.hidden)
            }
        .navigationTitle("تاريخ الأسعار")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PriceHistoryView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PriceHistoryList()
                .environmentObject(model)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("تم") { dismiss() }
                    }
                }
        }
    }

}
