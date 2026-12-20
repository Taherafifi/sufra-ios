import SwiftUI

/// Which tab is showing. A finding that names a tab has to take him to that tab: pushing the same
/// screen inside الرئيسية leaves the tab bar saying الرئيسية, and a door that looks like it did not
/// work is worse than a label that never claimed to be one.
final class TabRouter: ObservableObject {
    @Published var tab: RootTab = .home

    /// تاب بيتداس وهو مفتوح معناه «رجّعني لأول الشاشة»، مش «ما تعملش حاجة»: الرقم بتاع التاب
    /// بيتزوّد، والشاشة اللي شايلاه بتتبني من الجذر تاني (`RootView`). الشريط المرسوم بيقول
    /// للتاب إنه مفتوح، فالسكوت على الدوسة التانية كان بيقرا كإن الزرار بايظ.
    @Published private(set) var resets: [RootTab: Int] = [:]

    func retap(_ tab: RootTab) {
        resets[tab, default: 0] += 1
    }

    /// اللي الشاشة بتقراه عشان تبني نفسها من الجذر: بيبدأ من صفر وبيزيد مع كل دوسة على تاب مفتوح.
    func resetCount(_ tab: RootTab) -> Int { resets[tab] ?? 0 }
}

