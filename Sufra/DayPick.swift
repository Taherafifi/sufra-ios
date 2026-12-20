import Foundation

/// يوم مكتوب في خانة: هل هو تاريخ موجود فعلاً؟
///
/// خانات التاريخ كانت خانات كتابة حرة، فأي نص بيعدي: «٣٠ فبراير» بيتقري تاريخ، والشاشة بتحفظه.
/// هنا الفحص: التاريخ لازم يتفك ويكون نفسه اللي اتكتب — يوم ٣٠ في شهر ٢ مش موجود، فمش تاريخ.
enum DayPick {

    /// التاريخ لو الخانة فيها يوم موجود بالفعل، وإلا nil.
    static func date(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              parts[0].count == 4, parts[1].count == 2, parts[2].count == 2 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = BooksTime.zone
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        // the day has to exist in that month: 30 February is not a date, it is a typo
        guard let found = calendar.date(from: components) else { return nil }
        let back = calendar.dateComponents([.year, .month, .day], from: found)
        guard back.year == year, back.month == month, back.day == day else { return nil }
        return found
    }

    /// اليوم بالشكل اللي الدفتر بيخزنه.
    static func day(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = BooksTime.zone
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// اللي يتقال للضابط لو الخانة مش تاريخ، و nil لو سليمة.
    static func problem(_ text: String) -> String? {
        date(text) == nil ? "التاريخ مش مظبوط. اختاره من المنتقي." : nil
    }

    /// الاختيار من المنتقي: اليوم بيتكتب بالشكل اللي المستند بيحتفظ بيه، والمنتقي بيتقفل.
    static func apply(_ picked: Date, day: inout String, open: inout Bool) {
        day = DayText.day(picked)
        open = false
    }
}
