import Foundation

/// One reader for every figure the manager types (item 115). A number the reader can type is kept
/// as text so an empty box stays empty, and this is the only place that text becomes a number.
///
/// The screens used to read numbers two ways: some stripped only the ASCII comma, others also
/// handled the Arabic decimal separator, and none of them folded Arabic-Indic digits — so the same
/// amount typed in Arabic was zero on one screen and a number on another. Everything goes through
/// here now: the digits are folded to ASCII, the Arabic decimal separator becomes a point, and both
/// thousands marks and the spaces around the figure are dropped.
func parseNumber(_ text: String) -> Double {
    // The same strict scan `NumberField.read` uses, not the lenient fold: the fold drops every
    // comma, so «1,5» came out as 15 — a figure he never typed, written to the document as if he
    // had. A comma is a thousands mark only where it belongs (three digits and then a separator or
    // the end), and anything else is not a figure, so the answer is zero and the box is refused.
    NumberField.number(text) ?? 0
}

/// Arabic-first date helper: today as yyyy-MM-dd in the device's own calendar.
///
/// المنسّق كان ثابت ومكتوب مرة واحدة، ومنطقته الزمنية بتتقرا أول مرة بس. جهاز سافر أو غيّر
/// منطقته كان بيفضل يكتب «النهاردة» بمنطقة تانية حوالين نص الليل. بقى المنسّق بيتعمل وقت
/// النداء بمنطقة النداء نفسها، وبيتقبل منطقة صريحة عشان يتختبر.
enum DayText {
    /// «النهاردة» في دفتر الكتيبة (القاهرة)، مش بتوقيت الجهاز: `BooksTime`.
    static func today(zone: TimeZone = BooksTime.zone) -> String { day(Date(), zone: zone) }

    /// A date as the document stores it: yyyy-MM-dd in the zone in force at the call.
    static func day(_ date: Date, zone: TimeZone = .current) -> String {
        formatter(zone).string(from: date)
    }

    /// A stored day as a date, so a picker opens on what is in the document.
    static func date(_ day: String, zone: TimeZone = .current) -> Date? {
        formatter(zone).date(from: day)
    }

    /// منسّق جديد كل نداء، بمنطقة اللي بيتنادي وقتها.
    private static func formatter(_ zone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }
}
