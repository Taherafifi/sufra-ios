import Foundation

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
