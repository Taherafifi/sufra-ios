import Foundation

/// حذف المشتريات بيدخل السلة زي أي حذف تاني: الصف كامل بيفضل ٣٠ يوم، وبيرجع بصوره.
///
/// - **ليه صف في السلة:** الحذف الناعم (`del` على الصف) بيخرج المشتريات من الحساب للأبد ومفيش
///   طريق يرجّعها. السلة هي الطريق — نفس قاعدة الوجبات والضباط والسدادات.
/// - **الصور:** صور الفواتير مابتتمسحش مع الحذف. بتفضل مع الصف في السلة، ومسحها (على السيرفر
///   أو على الجهاز) بيتأجل لما مهلة الـ٣٠ يوم تخلص. `heldPhotos` هي اللي بتقول للسيرفر يستنى.
///
/// حكم الناظر: بند ٤ في `#b128xq`. العيب اللي اتسمّى في بريف الباب الأول: `F-BRK-07`.
enum PurchaseTrash {

    /// نوع الصف في السلة. الشاشة بتقراه من نفس المكان ده في `TrashView.kindName`.
    static let kind = "buy"

    /// الاسم اللي بيتعرض في السلة: صنف المشتريات، وبس لما يكون فاضي «مشتريات».
    static func label(_ row: [String: Any]) -> String {
        let item = ((row["item"] as? String) ?? "").trimmingCharacters(in: .whitespaces)
        return item.isEmpty ? "مشتريات" : item
    }

    /// صف السلة اللي الحذف بيكتبه. الصف الخام بيتحفظ زي ما هو، عشان اللي راجع هو السطر نفسه
    /// بالحرف — بالصنف والمورد والصور — مش نسخة ناقصة منه.
    static func entry(_ row: [String: Any], at millis: Double, id: String) -> [String: Any] {
        ["id": id, "kind": kind, "label": label(row), "at": millis, "row": row]
    }

    /// جملة الرفض لما الصف اللي في السلة مش قابل للاسترجاع. الرفض بيتقال **قبل** أي مسح:
    /// صف بيتشال من السلة وما بيرجعش أسوأ من صف بيفضل مكانه ومكتوب ليه ليه مش راجع.
    static func refusal(_ payload: [String: Any]) -> String? {
        if payload.isEmpty {
            return "الصف ده في السلة مالوش نسخة محفوظة من المشتريات، فمش هينفع يرجّع. "
                + "لو مش محتاجه امسحه نهائي."
        }
        let id = (payload["id"] as? String) ?? ""
        if id.isEmpty {
            return "صف المشتريات اللي في السلة مالوش معرّف، ومش هقدر أرجّعه لجدول المشتريات."
        }
        return nil
    }

    /// المشتريات بعد ما الصف يرجع من السلة: بيرجع لمكانه بكل حقوله وعلامة المسح بتتشال.
    /// `nil` يعني مرفوض — وساعتها المستند مايتغيّرش خالص.
    static func returned(_ payload: [String: Any], into buys: [[String: Any]]) -> [[String: Any]]? {
        if refusal(payload) != nil { return nil }
        let id = (payload["id"] as? String) ?? ""
        var row = payload
        row.removeValue(forKey: "del")
        var out = buys
        if let i = out.firstIndex(where: { ($0["id"] as? String) == id }) {
            out[i] = row
        } else {
            // الصف اتشال خلاص من `buys` (تنضيف قديم أو كتابة من الويب): بيرجع زي ما كان
            out.append(row)
        }
        return out
    }

    /// صور المشتريات اللي مهلة السلة خلصت عليها: دي اللي مسحها بقى مسموح. اللي بيحصل في
    /// `writeDoc` بعد ما الحفظ ينجح، فاللي بيضيع هو الملف المحلي اللي عمره عدّى الـ٣٠ يوم.
    /// (الصور اللي اترفعت للسيرفر بتمشي من `pruneReceipts` بنفس الشرط.)
    static func expiredPhotos(_ doc: [String: Any], now: Double) -> Set<String> {
        let rows = DocRows.read(doc, "trash").rows.filter { ($0["kind"] as? String) == kind }
        var out: Set<String> = []
        for row in rows {
            let at = (row["at"] as? Double) ?? 0
            // اللي مالوش وقت حذف ماينفعش نقول إنه عدّى: بيتساب
            guard at > 0, now - at >= DocPrune.trashWindow else { continue }
            let payload = (row["row"] as? [String: Any]) ?? [:]
            for id in (payload["ph"] as? [String]) ?? [] where !id.isEmpty { out.insert(id) }
        }
        return out
    }

    /// صور الفواتير اللي لسه في مهلة السلة: صور مشتريات ممسوحة وصفها في السلة لسه جوه الـ٣٠ يوم.
    /// حذف الصور بيتأجل لحد ما المهلة تخلص. الصف اللي مالوش وقت حذف بيمسك صوره: مانعرفش نقول
    /// إن مهلة عدّت من غير ما يقول إمتى اتحذف — وضياع إيصال أسوأ من إيصال قعد يوم زيادة.
    static func heldPhotos(_ doc: [String: Any], now: Double) -> Set<String> {
        let rows = DocRows.read(doc, "trash").rows.filter { ($0["kind"] as? String) == kind }
        var out: Set<String> = []
        for row in rows {
            let at = (row["at"] as? Double) ?? 0
            if at > 0 && now - at >= DocPrune.trashWindow { continue }
            let payload = (row["row"] as? [String: Any]) ?? [:]
            for id in (payload["ph"] as? [String]) ?? [] where !id.isEmpty { out.insert(id) }
        }
        return out
    }
}
