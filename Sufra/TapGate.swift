import Foundation

/// بوّابة الضغط: أول ضغطة بتاخد البوّابة، واللي بعدها بترجع من غير شغل.
///
/// تسجيل الدخول كان بيمشي لـ`model.signIn` من غير ما يقفل الزرار — `busy` كان بيتظبط في مسار
/// التسجيل بس. فضغطتين على نت بطيء = محاولتين متوازيتين، وعدّاد قفل المحاولات بيعدّهم
/// الاتنين، فيقفل الحساب على صاحبه بمحاولات هو ما عملهاش.
struct TapGate {
    private(set) var busy = false

    /// بترجع true لو الضغطة دي هي اللي هتشتغل.
    mutating func take() -> Bool {
        if busy { return false }
        busy = true
        return true
    }

    mutating func release() { busy = false }
}
