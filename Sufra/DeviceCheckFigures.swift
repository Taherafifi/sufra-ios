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
