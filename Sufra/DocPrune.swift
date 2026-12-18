import Foundation

/// التنضيف اللي بيمشي مع كل كتابة: المستند ما بيكبرش بصفوف ميتة.
///
/// - **السلة:** الصف بيفضل ٣٠ يوم وبعدها بيتشال، وآخر ٢٠٠ صف بس. دي نفس النافذة اللي
///   `TrashView.kept` بتقرا بيها، فالصف اللي بيتشال هنا هو نفسه اللي الشاشة مش بترجّعه أصلاً:
///   الشاشة كانت بتخفي القديم، والمستند كان بيفضل شايله للأبد.
///
/// التنضيف بيتنادى من `writeDoc`، فمفيش كتابة بتعدّي من غيره، ومفيش مهمة تانية لازم تفتكره.
enum DocPrune {

    /// ٣٠ يوم بالمللي ثانية، زي السلة.
    static let trashWindow: Double = 30 * 24 * 3600 * 1000
    /// آخر ٢٠٠ صف، زي السلة.
    static let trashKeep = 200

    /// الصفوف اللي بتفضل من السلة: اللي لسه في النافذة، وآخر ٢٠٠ منهم.
    /// الصف اللي مالوش وقت صالح بيتشال، زي ما `TrashView.kept` بتقول.
    static func keptTrash(_ rows: [[String: Any]], now: Double) -> [[String: Any]] {
        let live = rows.filter { row in
            let at = (row["at"] as? Double) ?? 0
            return at > 0 && now - at < trashWindow
        }
        return Array(live.suffix(trashKeep))
    }

    /// المستند بعد التنضيف. `now` بالمللي ثانية زي اللي بيتكتب في الصفوف.
    static func applied(_ doc: [String: Any], now: Double) -> [String: Any] {
        var out = doc
        if let trash = doc["trash"] as? [[String: Any]] {
            out["trash"] = keptTrash(trash, now: now)
        }
        return out
    }
}
