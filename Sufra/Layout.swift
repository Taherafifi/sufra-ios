import SwiftUI

enum Layout {
    /// المسافة اللي بتتساب تحت آخر سطر عشان الشريط العايم ما يغطيهوش.
    ///
    /// الرقم مقاس من صورة بناء ١٧ نفسها (02-home-65a5be7f.png، ١٢٠٦×٢٦٢٢ بثلاث أضعاف): الشريط
    /// بيبدأ على ٧٩٤ نقطة من فوق وينتهي على ٨٥٩، يعني ارتفاعه ٥٨ نقطة وقبل آخر الشاشة بـ ١٥ نقطة.
    /// ١٢٠ = ٥٨ + ١٥ + ٤٧ هوا، فآخر كارت بيقدر يتسحب لفوق ويبان كامل فوق الشريط.
    static let tabBarClearance: CGFloat = 120
}

extension View {
    /// بيضمن إن آخر حاجة في السكرول تقدر تطلع فوق الشريط العايم. مش بيمنع إن المحتوى يعدي
    /// ورا الشريط وهو بيتسحب: الشريط الزجاجي العايم بيوري اللي وراه، وده سلوك النظام مش الخط.
    func tabBarClearance() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: Layout.tabBarClearance)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
