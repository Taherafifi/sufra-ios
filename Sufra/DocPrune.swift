import Foundation

/// التنضيف اللي بيمشي مع كل كتابة: المستند ما بيكبرش بصفوف ميتة.
///
/// - **السلة:** الصف بيفضل ٣٠ يوم وبعدها بيتشال، وآخر ٢٠٠ صف بس. دي نفس النافذة اللي
///   `TrashView.kept` بتقرا بيها، فالصف اللي بيتشال هنا هو نفسه اللي الشاشة مش بترجّعه أصلاً:
///   الشاشة كانت بتخفي القديم، والمستند كان بيفضل شايله للأبد.
/// - **المشتريات الممسوحة:** الصف الكامل بيتحوّل لأثر ناقص: معرّف وتاريخ ومبلغ وفترة ووقت
///   المسح، من غير اسم صنف ولا مورد ولا صور. الأثر بيفضل لحد ما الفترة اللي اتولد فيها تعدّي
///   عليها شهرين، وبعدها بيتشال. اللي اتحذف بيفضل في السجل، والتفاصيل اللي ممكن تتناقض مع
///   الحساب مابتفضلش في المستند.
///
/// التنضيف بيتنادى من `writeDoc`، فمفيش كتابة بتعدّي من غيره، ومفيش مهمة تانية لازم تفتكره.
enum DocPrune {

    /// ٣٠ يوم بالمللي ثانية، زي السلة.
    static let trashWindow: Double = 30 * 24 * 3600 * 1000
    /// آخر ٢٠٠ صف، زي السلة.
    static let trashKeep = 200
    /// الأثر بيتشال لما الفترة اللي اتولد فيها تعدّي عليها قد كده من الفترات.
    static let tombstonePeriods = 2
    /// الحقول اللي بتفضل في أثر المشتريات الممسوحة.
    static let tombstoneKeys = ["id", "d", "total", "del", "p"]

    /// الصفوف اللي بتفضل من السلة: اللي لسه في النافذة، وآخر ٢٠٠ منهم.
    /// الصف اللي مالوش وقت حذف بيتساب: `TrashView.kept` بتعرضه قابل للاسترجاع، فمسحه من المستند
    /// كان بيمسحه للأبد من غير كلمة — أي حفظ عادي كان بيقتل صف الشاشة بتقول إنه لسه راجع
    /// (F-BRK-07). الصف بيعدّي نافذته بس لما يقول إمتى اتحذف.
    static func keptTrash(_ rows: [[String: Any]], now: Double) -> [[String: Any]] {
        let live = rows.filter { row in
            let at = (row["at"] as? Double) ?? 0
            guard at > 0 else { return true }
            return now - at < trashWindow
        }
        return Array(live.suffix(trashKeep))
    }

    /// المشتريات بعد التنضيف: الحيّة زي ما هي، والممسوحة أثر ناقص أو مش موجودة.
    static func prunedBuys(_ rows: [[String: Any]], period: Double) -> [[String: Any]] {
        rows.compactMap { row in
            guard let del = row["del"] as? Double, del > 0 else { return row }
            let p = (row["p"] as? Double) ?? 0
            // صف بلا فترة معروفة بيتساب أثره: مانعرفش نقول إنه قديم.
            if p > 0 && period - p > Double(tombstonePeriods) { return nil }
            return tombstone(row)
        }
    }

    /// الأثر الناقص: اللي بيتحكي عنه وبس، والصور والأسماء بتتشال.
    static func tombstone(_ row: [String: Any]) -> [String: Any] {
        var out: [String: Any] = [:]
        for key in tombstoneKeys {
            if let value = row[key] { out[key] = value }
        }
        return out
    }

    /// المستند بعد التنضيف. `now` بالمللي ثانية زي اللي بيتكتب في الصفوف.
    static func applied(_ doc: [String: Any], now: Double) -> [String: Any] {
        var out = doc
        if let trash = doc["trash"] as? [[String: Any]] {
            out["trash"] = keptTrash(trash, now: now)
        }
        if let buys = doc["buys"] as? [[String: Any]] {
            out["buys"] = prunedBuys(buys, period: (doc["per"] as? Double) ?? 0)
        }
        return out
    }
}
