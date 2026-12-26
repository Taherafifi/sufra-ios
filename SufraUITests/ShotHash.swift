import XCTest
import CryptoKit

extension XCUIScreenshot {
    /// بصمة بايتات الصورة.
    ///
    /// `xcrun xcresulttool export attachments` بيسيب أسماء الملفات UUID وبيمسح اسم اللقطة اللي
    /// التست حاطّه (`04-closing-with-shortfall`)، فمفيش طريقة تعرف أنهي ملف هو أنهي لقطة من غير
    /// عين تدوّر. البصمة دي بتربط الاتنين: التست بيطبع `SHOT-HASH: <الاسم> <البصمة>`، وخطوة
    /// التصدير بتحسب نفس البصمة على الملفات وتكتب `shots/manifest.txt`.
    var shotHash: String {
        Insecure.MD5.hash(data: pngRepresentation).map { String(format: "%02x", $0) }.joined()
    }
}
