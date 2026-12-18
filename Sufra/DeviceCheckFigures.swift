import Foundation

/// فحص «الأرقام والتاريخ بالعربي» في شاشة فحص الجهاز.
///
/// الشاشة كانت بتبني الفورماتير، تطبع اللي طلع، وتحط «تمام» في كل الأحوال — يعني الفحص كان
/// بيقول إن الأرقام العربية شغالة حتى لو الجهاز رجّع أرقام لاتينية. الدالة دي هي الحكم:
/// «تمام» بس لو الناتج فيه أرقام هندية عربية فعلاً، والتاريخ فيه رقم عربي واسم شهر.
///
/// أرقام التطبيق نفسها لاتينية بالقصد (`NumberText`)، فالفحص هنا على لغة الجهاز العربية،
/// ودي اللي الجملة على الشاشة بتوعد بيها.
enum DeviceCheckFigures {

    struct Result: Equatable {
        let detail: String
        let level: String   // ok, warn
    }

    private static let arabicDigits = Set("٠١٢٣٤٥٦٧٨٩")

    static func arabic(now: Date = Date(), locale: String = "ar_EG") -> Result {
        let number = NumberFormatter()
        number.locale = Locale(identifier: locale)
        number.numberStyle = .decimal
        number.maximumFractionDigits = 1

        let date = DateFormatter()
        date.locale = Locale(identifier: locale)
        date.dateFormat = "d MMMM yyyy"

        let numberText = number.string(from: 1234.5) ?? ""
        let dateText = date.string(from: now)
        let shown = (numberText.isEmpty ? "؟" : numberText) + " · " + (dateText.isEmpty ? "؟" : dateText)

        let figuresAreArabic = numberText.contains(where: arabicDigits.contains)
        let dateIsArabic = dateText.contains(where: arabicDigits.contains)
            && dateText.contains(where: { $0.isLetter })

        if figuresAreArabic && dateIsArabic { return Result(detail: shown, level: "ok") }
        return Result(detail: shown + " — طلعت لاتينية مش عربية على الجهاز ده", level: "warn")
    }
}

/// ١٢٧ — فحص الاتصال. الشاشة كانت بتقرا «مفيش رسائل» على إنه «مفيش رد من السيرفر»، لأن الطلب
/// الفاشل والشات الفاضي بيرجعوا نفس القايمة الفاضية. السطر بقى بيفرّق بين التلات حالات.
enum DeviceCheckNet {

    struct Line: Equatable {
        let detail: String
        let level: String   // ok, warn, bad
    }

    static func line(answered: Bool, count: Int, seconds: Double) -> Line {
        let time = String(format: "%.1f", seconds)
        guard answered else {
            return Line(detail: "مفيش رد من السيرفر في \(time) ثانية. اتأكد من النت.", level: "bad")
        }
        if count == 0 {
            return Line(detail: "السيرفر رد في \(time) ثانية، ومفيش رسائل في الشات لسه", level: "ok")
        }
        return Line(detail: "رد في \(time) ثانية", level: seconds > 6 ? "warn" : "ok")
    }
}
