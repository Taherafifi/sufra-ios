import Foundation

/// What the purchases form collects. Strings stay strings until the save, the
/// same way the web form reads its inputs.
struct BuyDraft {
    var d: String = ""
    var item: String = ""
    var unit: String = ""
    var qty: String = ""
    var pieces: String = ""
    var total: String = ""
    /// c = paid in full, d = credit, p = part paid
    var mode: String = "c"
    var paidPart: String = ""
    var who: String = ""
    /// empty means the drawer paid, otherwise a custody holder's name
    var custody: String = ""
    /// f = food, m = نثريات, mm = نثريات على الوجبة, gas = أنبوبة
    var kind: String = "f"
    var photos: [String] = []

    var paid: Double {
        let t = num(total)
        switch mode {
        case "c": return t
        case "d": return 0
        default: return min(t, num(paidPart))
        }
    }

    func num(_ s: String) -> Double { parseNumber(s) }
}


/// سبب رفض مسح مشتريات، أو nil لو المسح مسموح. الاتنين قبل أي تغيير في المستند، وكل واحد بجملته:
/// واحد بيقول «فيه فلوس اتدفعت»، والتاني بيقول «الصف ده اتصرف».
enum PurchaseDeleteGuard {
    /// The guard takes the row's id, not the row: the screen's copy can be older than the record,
    /// so a stale one cannot be handed in at all. Everything it checks is read from the document,
    /// and an id the document does not have is nothing to refuse — the delete would find no row.
    static func refusal(doc: BattalionData, buyID: String) -> String? {
        guard let row = doc.buys.first(where: { $0.id == buyID }) else { return nil }
        // Money already paid against this supplier in this period would stay behind as a credit no
        // screen shows: the debt goes with the row and the payment does not, so the supplier drops off
        // every list and the drawer is short by a figure nothing points at.
        let paidOnRow = row.paid
        let paidToSupplier = doc.spends
            .filter { $0.k != "settle" && $0.who == row.who && $0.per == row.per }
            .reduce(0.0) { $0 + $1.amount }
        if paidOnRow > 0.005 || paidToSupplier > 0.005 {
            let figure = paidOnRow > 0.005 ? paidOnRow : paidToSupplier
            return "اتدفع على المشتريات دي " + Theme.number(figure) + " جنيه لـ " + row.who + ". "
                + "لو مسحتها، السداد بيفضل في الدفاتر من غير المشتريات اللي هو عنها، والمورد يبان له فلوس "
                + "مش على أي شاشة. امسح سداد المورد الأول من «المصروف»، وبعدها امسح المشتريات."
        }
        // البضاعة اللي جت من المشتريات دي لو اتاكلت خلاص، الصف مش غلطة تتشال: الوجبات لسه شايلة
        // استهلاكها، فالمخزون هينزل تحت الصفر.
        if let line = StockEngine.compute(doc).lines.first(where: { $0.name == row.item }),
           // a unit that does not convert says nothing about what was eaten, so it cannot refuse
           let brought = Units.convert(row.qty, from: row.unit, to: line.unit) {
            if line.qty < brought - 0.005 {
                return row.item + " اللي جت من المشتريات دي اتاكلت، فاضل "
                    + Theme.number(max(0, line.qty)) + " " + line.unit + " من "
                    + Theme.number(brought) + " " + line.unit + "."
            }
        }
        return nil
    }
}

extension AppModel {

    /// Port of the web app's addBuy(): same checks, same row written into buys[].
    /// Returns true when the row was written.
    func saveBuy(_ draft: BuyDraft) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil

        let item = draft.item.trimmingCharacters(in: .whitespaces)
        let who = draft.who.trimmingCharacters(in: .whitespaces)
        let day = draft.d.isEmpty ? today : draft.d

        // the boxes are read once (item 44): a figure the app cannot read is refused with its own
        // sentence, and a written zero is a figure the checks below still refuse as a purchase
        let qtyTaken = NumberField.read(draft.qty).take("الكمية", .count)
        let totalTaken = NumberField.read(draft.total).take("إجمالي السعر", .figure)
        let piecesTaken = NumberField.read(draft.pieces).take("عدد القطع", .optional)
        if let why = qtyTaken.sentence ?? totalTaken.sentence ?? piecesTaken.sentence {
            error = why
            return false
        }
        let qty = qtyTaken.figure ?? 0
        let total = totalTaken.figure ?? 0

        if item.isEmpty { error = "اكتب الصنف"; return false }

        if draft.mode == "p", let why = NumberField.read(draft.paidPart).take("المبلغ المدفوع", .figure).sentence {
            error = why
            return false
        }
        let paid = draft.paid
        if draft.mode == "p" && !(paid > 0 && paid < total) {
            error = "اكتب المبلغ المدفوع (أقل من الإجمالي)"
            return false
        }
        if paid < total && who.isEmpty {
            error = "اختار المورد (آجل) أو اكتب اسمه"
            return false
        }
        if draft.kind == "gas" && qty != 1 {
            error = "سجّل الأنبوبة في حركة مشتريات لوحدها: كمية ١ وبسعرها"
            return false
        }

        let id = "b" + String(UUID().uuidString.prefix(8))
        var row: [String: Any] = [
            "id": id,
            "item": item,
            "unit": draft.unit.trimmingCharacters(in: .whitespaces).isEmpty
                ? "وحدة" : draft.unit.trimmingCharacters(in: .whitespaces),
            "qty": qty,
            "total": total,
            "d": day,
            "k": draft.kind,
            "paid": (paid * 100).rounded() / 100,
            "cu": draft.mode == "d" ? "" : draft.custody,
            "p": doc.per,
            "at": Date().timeIntervalSince1970 * 1000,
            "who": who,
            "by": member?.displayName ?? "",
            "ph": draft.photos
        ]
        let pieces = piecesTaken.figure ?? 0
        row["cnt"] = pieces > 0 ? pieces : NSNull()

        var docJSON = rawDoc
        // the purchase list is read whole before it is written: a write over an entry nobody can
        // read drops that entry, and a purchase is money (item 77ب)
        guard var buys = DocRows.writable(docJSON["buys"]) else { refuseRowsWrite(); return false }
        buys.append(row)
        docJSON["buys"] = buys

        // A cylinder bought here becomes the cylinder the meals draw from: its full price is
        // what it holds, and it waits its turn if one is still open.
        if draft.kind == "gas" {
            let cents = (total * 100).rounded()
            guard var cylinders = DocRows.writable(docJSON["gasCylinders"]) else {
                refuseRowsWrite()
                return false
            }
            cylinders.append([
                "id": "c" + String(UUID().uuidString.prefix(8)),
                "date": day,
                "source": "b",
                "costCents": cents,
                "remainingCents": cents,
                "percent": 100,
                "fromPeriod": doc.per,
                "closed": false,
                "waiting": GasSource.active(doc) != nil
            ])
            docJSON["gasCylinders"] = cylinders
        }

        var logLine = "تسجيل مشتريات " + item + " " + Theme.number(total)
        if paid < total { logLine += " (آجل \(Theme.number(total - paid)) لـ \(who))" }
        if !draft.custody.isEmpty && draft.mode != "d" { logLine += " من عهدة " + draft.custody }
        appendLog(&docJSON, logLine)

        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Removes a purchase. Gas rows are blocked the same way the web app blocks
    /// them, because the cylinder cost is tied to a distribution.
    func deleteBuy(_ buy: Buy) async {
        if buy.k == "gas" {
            error = "حركة أنبوبة الغاز مرتبطة بتوزيع التكلفة. التصحيح يحتاج مراجعة."
            return
        }
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        // A purchase from a closed period is not deleted from here. The stock counts every buy
        // whatever its period while the drawer counts the open one, so removing a closed-month row
        // lowers today's stock, moves no cash and opens a gap on the card — with the archived month
        // still showing it. The spend delete already refuses the same thing.
        if buy.per != doc.per {
            error = "المشتريات دي من فترة مقفولة، ومينفعش تتمسح من هنا. أرصدة الفترة المقفولة ما بتتغيّرش: "
                + "افتح الشهر الأول لو لازم تتصلّح."
            return
        }
        // الرفض بيتحسب في مكان واحد قابل للاختبار، وبجملتين مختلفتين: واحدة للفلوس وواحدة للبضاعة
        // اللي اتاكلت. الاتنين قبل أي تغيير في المستند.
        if let reason = PurchaseDeleteGuard.refusal(doc: doc, buyID: buy.id) {
            error = reason
            return
        }
        // مسح ناعم: الصف بيفضل في المستند بتاريخه ومورده وكل اللي اتسجل عليه، وعليه علامة `del`.
        // القراءة بتستخدم `BattalionData.buys` اللي بيتخطى الممسوح، فالصف ما بيدخلش في أي مجموع،
        // وبيفضل مقروء للتاريخ من `allBuys`.
        var docJSON = rawDoc
        guard var buys = DocRows.writable(docJSON["buys"]) else { refuseRowsWrite(); return }
        let stamp = (Date().timeIntervalSince1970 * 1000).rounded()
        if let i = buys.firstIndex(where: { ($0["id"] as? String) == buy.id }) {
            buys[i]["del"] = stamp
        }
        docJSON["buys"] = buys
        appendLog(&docJSON, "مسح مشتريات " + buy.item + " " + Theme.number(buy.total)
                  + " — الاسم اتشال والحساب فضل")
        await push(docJSON, expectedVersion: version)
        if error == nil {
            for id in buy.ph { PhotoStore.delete(id) }
        }
    }

    /// Attaches receipt photos to a purchase. قرار طاهر: **صورتين بالكتير** لكل أمر شراء —
    /// واللي زيادة بيترفض بكلامه، مش بيتقصّ في السكات.
    func attachPhotos(_ ids: [String], to buyID: String) async {
        guard !ids.isEmpty else { return }
        guard session != nil, !battalionID.isEmpty else { return }
        var docJSON = rawDoc
        guard var buys = DocRows.writable(docJSON["buys"]) else { refuseRowsWrite(); return }
        guard let idx = buys.firstIndex(where: { ($0["id"] as? String) == buyID }) else { return }
        var ph = buys[idx]["ph"] as? [String] ?? []
        if let why = ReceiptStorage.photoProblem(existing: ph, adding: ids.count) {
            error = why
            return
        }
        ph.append(contentsOf: ids.prefix(ReceiptStorage.photoRoom(existing: ph)))
        buys[idx]["ph"] = ph
        docJSON["buys"] = buys
        await push(docJSON, expectedVersion: version)
    }

    var buyDays: [BuyDay] { PurchasesEngine.dayGroups(doc) }
    var priceHistory: [PriceRow] { PurchasesEngine.priceHistory(doc) }
    var suppliers: [String] { PurchasesEngine.suppliers(doc) }
    var custodyNames: [String] { PurchasesEngine.custodyNames(doc) }
}

/// Appends one line to the change log the same way the web app's logIt does,
/// and keeps the log at 600 lines.
extension AppModel {
    func appendLog(_ docJSON: inout [String: Any], _ text: String) {
        // the log is the one list that is read row by row and rewritten with what it could read: a
        // line nobody can read is not money, and the count of it already shows in «المزيد» (item 113)
        var log = DocRows.read(docJSON, "log").rows
        log.append([
            "t": Date().timeIntervalSince1970 * 1000,
            "u": member?.displayName ?? "",
            "a": text
        ])
        if log.count > 600 { log.removeFirst(log.count - 600) }
        docJSON["log"] = log
    }
}

extension AppModel {

    /// Registers a supplier's name so a payment can be recorded against him. The debt itself is
    /// written where it belongs — an unpaid purchase, or an opening debt — so this adds the name
    /// with nothing owed rather than inventing a figure.
    func addSupplier(_ name: String) async -> Bool {
        let clean = name.trimmingCharacters(in: .whitespaces)
        guard session != nil, !battalionID.isEmpty, !clean.isEmpty else { return false }
        error = nil
        if BalanceEngine.debts(doc).keys.contains(where: { $0 == clean }) { return true }
        guard var rows = writableRows("odebt") else { return refuseRowsWrite() }
        rows.append(["who": clean, "a": 0])
        return await writeDoc("تسجيل مورد جديد: " + clean) { doc in
            doc["odebt"] = rows
        }
    }
}

extension AppModel {

    /// «اسم المورد غلط»: the same supplier under the right name. Every row that carries the old name
    /// is rewritten in one write, so no purchase or payment is left behind under a name nobody reads.
    /// The refusal cases are the engine's: an empty name, the same name, or a name another supplier
    /// already has — two debts that became one would add together with nothing saying they were two.
    func renameSupplier(from: String, to: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        if let why = SupplierEngine.renameProblem(rawDoc, from: from, to: to) {
            error = why
            return false
        }
        let clean = to.trimmingCharacters(in: .whitespaces)
        guard let next = SupplierEngine.renamed(rawDoc, from: from, to: clean) else {
            error = "الاسم ما اتغيّرش. جرّب تاني."
            return false
        }
        var docJSON = next
        appendLog(&docJSON, "تغيير اسم المورد: «\(from)» بقى «\(clean)»")
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// A supplier typed by mistake: nothing was ever bought from him or paid to him, so the name goes.
    /// A supplier with any movement is refused here and pointed at the archive instead.
    func deleteSupplier(_ name: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        if let why = SupplierEngine.deleteProblem(rawDoc, name: name) {
            error = why
            return false
        }
        guard let next = SupplierEngine.deleted(rawDoc, name: name) else {
            error = "ما اتمسحش. جرّب تاني."
            return false
        }
        var docJSON = next
        appendLog(&docJSON, "مسح مورد: «\(name)» — مالوش حركات")
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// He is not dealt with any more. The name stops being offered in the pickers, and everything he
    /// was part of keeps his name: what is still owed to him is still owed, and the report still reads.
    func archiveSupplier(_ name: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        if let why = SupplierEngine.archiveProblem(rawDoc, name: name) {
            error = why
            return false
        }
        guard let next = SupplierEngine.archivedDoc(rawDoc, name: name) else {
            error = "ما اتأرشفش. جرّب تاني."
            return false
        }
        var docJSON = next
        appendLog(&docJSON, "أرشفة مورد: «\(name)» — تاريخه فضل باسمه")
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Bringing an archived supplier back to the pickers.
    func restoreSupplier(_ name: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        if let why = SupplierEngine.restoreProblem(rawDoc, name: name) {
            error = why
            return false
        }
        guard let next = SupplierEngine.restoredDoc(rawDoc, name: name) else {
            error = "ما رجعش. جرّب تاني."
            return false
        }
        var docJSON = next
        appendLog(&docJSON, "رجوع مورد من الأرشيف: «\(name)»")
        await push(docJSON, expectedVersion: version)
        return error == nil
    }
}
