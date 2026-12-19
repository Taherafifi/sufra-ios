import Foundation

/// كلام الرفع اللي بيفضل على الشاشة بعد ما الصورة تتحاول ترفع.
///
/// العيب (١٤٨): الرد على الرفع كان بيتكتب في `model.error`، وشاشة الفورم بتفضّي `model.error`
/// في `.onAppear`. ولما الكاميرا تقفل أو البوابة ترجع، الشاشة بتبدأ من جديد — فالرسالة اللي
/// لسه اتكتبت («اتحفظت على الموبايل بس») تختفي قبل ما الضابط يقراها.
///
/// عشان كده كلام الرفع بقى حال الفورم نفسه، مش حال الشاشة اللي تحته.
enum UploadNote {

    static let phoneOnly = "الصورة اتحفظت على الموبايل بس — مفيش نت يرفعها للكتيبة."
    static let failed = "الصورة ما اترفعتش، ولسه على الموبايل. جرّب ترفعها تاني."

    /// اللي يتكتب بعد محاولة رفع واحدة.
    static func after(uploaded: Bool, keptOnPhone: Bool, serverSaid: String? = nil) -> String {
        if uploaded { return "" }
        let said = (serverSaid ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !said.isEmpty { return said }
        return keptOnPhone ? phoneOnly : failed
    }
}
