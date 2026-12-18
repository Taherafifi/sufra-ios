import Foundation

/// توقيت الدفتر: الكتيبة في القاهرة، والدفتر بتاعها مش بتاع الجهاز.
///
/// ضابط مسافر بياخد توقيت تاني ويكتب وجبة ٢٣:٣٠. لو اليوم اتحسب بتوقيت جهازه، الوجبة تتحسب
/// على يوم غلط في دفتر الكتيبة — وده رقم فلوس مش عرض شاشة. اليوم بيتحسب هنا دايمًا.
///
/// **اليوم بس.** أوقات العرض العادية (الساعة في سطر، وقت السجل) بتفضل بتوقيت الجهاز زي ما هي.
enum BooksTime {

    static let zoneIdentifier = "Africa/Cairo"

    /// منطقة الدفتر. لو النظام مالقاهاش، بنرجع لتوقيت الجهاز بدل ما نقع.
    static var zone: TimeZone { TimeZone(identifier: zoneIdentifier) ?? .current }

    /// «النهاردة» في دفتر الكتيبة.
    static func today(_ now: Date = Date()) -> String {
        DayText.day(now, zone: zone)
    }

    /// لحظة معيّنة كيوم في دفتر الكتيبة.
    static func day(_ date: Date) -> String {
        DayText.day(date, zone: zone)
    }

    /// يوم مخزّن، مقروء بتوقيت الدفتر.
    static func date(_ day: String) -> Date? {
        DayText.date(day, zone: zone)
    }
}
