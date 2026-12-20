import Foundation

/// The reader the manager's figures go through is `NumberField.read` / `NumberField.number`.
/// `parseNumber` — the old one that answered zero for anything it could not read — is gone: every
/// write path reads through the one reader, and a box that is not a figure is refused by name
/// instead of being written as a zero (items 44، 115، 264؛ قرار 5).

/// Arabic-first date helper: today as yyyy-MM-dd in the device's own calendar.
///
/// المنسّق كان ثابت ومكتوب مرة واحدة، ومنطقته الزمنية بتتقرا أول مرة بس. جهاز سافر أو غيّر
/// منطقته كان بيفضل يكتب «النهاردة» بمنطقة تانية حوالين نص الليل. بقى المنسّق بيتعمل وقت
/// النداء بمنطقة النداء نفسها، وبيتقبل منطقة صريحة عشان يتختبر.
enum DayText {
    /// «النهاردة» في دفتر الكتيبة (القاهرة)، مش بتوقيت الجهاز: `BooksTime`.
    static func today(zone: TimeZone = BooksTime.zone) -> String { day(Date(), zone: zone) }

    /// A date as the document stores it: yyyy-MM-dd in the zone in force at the call.
    static func day(_ date: Date, zone: TimeZone = BooksTime.zone) -> String {
        formatter(zone).string(from: date)
    }

    /// A stored day as a date, so a picker opens on what is in the document.
    static func date(_ day: String, zone: TimeZone = BooksTime.zone) -> Date? {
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
