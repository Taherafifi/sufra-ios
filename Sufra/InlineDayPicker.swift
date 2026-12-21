import SwiftUI

/// منتقي التاريخ اللي بيتقفل أول ما التاريخ يتغيّر.
///
/// الشاشات كانت بتفتح `DatePicker` جرافيكال جوه الصف وتسيبها مفتوحة: الصف بيفضل واخد نص
/// الشاشة، وبيزق اللي تحته، والمستخدم لازم يدوس تاني عشان يقفلها بعد ما اختار. هنا التقويم
/// نفسه، و`DayPick.apply` هو اللي بيحوّل الاختيار لتاريخ المستند ويقفل المفتوح.
struct InlineDayPicker: View {
    /// اسم الحقل على الشاشة
    let label: String
    /// التاريخ اللي المستند بيحتفظ بيه، `yyyy-MM-dd`
    let day: String
    /// اللي بيتنادى لما التاريخ يتغيّر
    let onChange: (Date) -> Void

    var body: some View {
        DatePicker(label,
                   selection: Binding(get: { DayText.date(day) ?? Date() },
                                      set: { onChange($0) }),
                   displayedComponents: .date)
            .datePickerStyle(.graphical)
            // أرقام لاتينية وأسماء عربية: نفس قرار T1، والـlocale لوحده بيطلّع ٠-٩
            .environment(\.locale, Locale(identifier: "ar_EG@numbers=latn"))
            // تقويم ميلادي صريح: جهاز بتقويم هجري بيفتح على نفس اليوم المخزّن، مش على تقويمه.
            .environment(\.calendar, Calendar(identifier: .gregorian))
    }
}
