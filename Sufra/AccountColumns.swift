import Foundation

/// الأعمدة اللي جدول الحساب بيرسمها لكل ضابط، والقاعدة إنها بتجمع على «الصافي».
///
/// الجدول كان ناقص عمودين — «مرحّل» و«مدعوم» — فالصف ماكانش بيجمع على الرقم اللي جنبه، واللي بيقارن
/// الأرقام كان لازم يجمّع بإيده ويطلع فرق (١٠٨). القاعدة هنا واحدة، والجدول والتست بيقروا منها.
enum AccountColumns {

    /// الصافي من الأعمدة: اللي أكله + نثرياته + اللي مدعوم عليه + اللي مرحّل من قبل − اللي دفعه.
    static func net(eaten: Double, incidentals: Double, subsidised: Double,
                    carried: Double, paid: Double) -> Double {
        eaten + incidentals + subsidised + carried - paid
    }

    /// هل الأعمدة المعروضة بتجمع على الصافي اللي في آخر الصف.
    static func addsUp(_ columns: [Double], net: Double) -> Bool {
        abs(columns.reduce(0, +) - net) < 0.005
    }
}
