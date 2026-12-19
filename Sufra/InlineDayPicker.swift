import SwiftUI

/// منتقي التاريخ اللي بيتقفل أول ما التاريخ يتغيّر.
///
/// الشاشات كانت بتفتح `DatePicker` جرافيكال جوه الصف وتسيبها مفتوحة: الصف بيفضل واخد نص
/// الشاشة، وبيزق اللي تحته، والمستخدم لازم يدوس تاني عشان يقفلها بعد ما اختار. هنا التقويم
/// نفسه، و`DayPick.apply` هو اللي بيحوّل الاختيار لتاريخ المستند ويقفل المفتوح.
enum DayPick {
    /// الاختيار: اليوم بيتكتب بالشكل اللي المستند بيحتفظ بيه (`yyyy-MM-dd`)، والمنتقي بيتقفل.
    static func apply(_ picked: Date, day: inout String, open: inout Bool) {
        day = DayText.day(picked)
        open = false
    }
}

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
            .environment(\.locale, Locale(identifier: "ar_EG"))
    }
}
