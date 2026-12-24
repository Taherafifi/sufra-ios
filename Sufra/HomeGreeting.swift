import Foundation

/// تحية الرئيسية: بالتوقيت المحلي للتليفون، وباسم الضابط اللي داخل بحسابه.
///
/// المنطق هنا في ملف Foundation بس (مش في الـView) عشان البوابة تختبره من غير محاكي:
/// «صباح الخير» من ٥ الصبح لـ١٢ الضهر، و«مساء الخير» غير كده. التوقيت بيتقري من ساعة
/// التليفون نفسها، مش من ساعة السيرفر ولا من يوم دفتر الحسابات.
enum HomeGreeting {
    /// أول ساعة من الصبح وآخر ساعة قبل الضهر. ٠–٤ ليل، فبتتحسب مساء.
    static let morningHours = 5..<12

    static func greeting(hour: Int) -> String {
        morningHours.contains(hour) ? "صباح الخير" : "مساء الخير"
    }

    static func greeting(at date: Date, calendar: Calendar = .current) -> String {
        greeting(hour: calendar.component(.hour, from: date))
    }

    /// «صباح الخير يا طاهر». الاسم لو فاضي (لسه مفيش عضو متسجل) التحية بتفضل لوحدها،
    /// ومابيتكتبش «يا» وراها فاضية.
    static func line(hour: Int, name: String) -> String {
        let who = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return who.isEmpty ? greeting(hour: hour) : greeting(hour: hour) + " يا " + who
    }

    static func line(at date: Date, name: String, calendar: Calendar = .current) -> String {
        line(hour: calendar.component(.hour, from: date), name: name)
    }

    /// شمس الصبح وقمر المساء: نفس ساعة التحية بالظبط، وأيقونات النظام بس.
    static func symbol(hour: Int) -> String {
        morningHours.contains(hour) ? "sun.max.fill" : "moon.fill"
    }

    /// يوم «yyyy-MM-dd» بتوقيت الجهاز.
    ///
    /// الهيدر **مش** بيستخدمها: الهيدر بياخد يوم الدفتر من `bookKey`. سايبينها لأن التحية وساعة
    /// اليوم لسه على ساعة التليفون، والتستات بتثبت الفرق.
    static func todayKey(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d",
                      parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// يوم الهيدر بتوقيت **الدفتر** (القاهرة)، زي `BooksTime.zone` — عشان الهيدر وشاشة التقفيل
    /// ما يقولوش تاريخين في نفس الجلسة. التحية تفضل على ساعة الجهاز (`Calendar.current`)،
    /// لأنها بتاعة الشخص مش بتاعة الدفتر.
    static func bookKey(_ date: Date = Date()) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = BooksTime.zone
        return todayKey(date, calendar: c)
    }
}
