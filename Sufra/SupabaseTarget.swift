import Foundation

/// المشروع اللي التطبيق بيكلمه.
///
/// الافتراضي دايمًا هو مشروع الإنتاج (`Config.swift:6`)، ونسخة الـrelease مابتعرفش حاجة عن أي
/// تبديل: كل حاجة ليها علاقة بالتبديل — التخزين المحلي، الحفظ، المسح — جوّه `#if DEBUG`، فمفيش
/// سطر منها بيتجمّع في الـrelease أصلًا. و`resolve` بترجّع الافتراضي قبل ما تلمس أي مدخل لما
/// `allowOverride` تبقى false.
///
/// السبب إن الدالة نفسها برّه `#if DEBUG`: عشان الخاصية اللي مهمة — «الـrelease بيتجاهل أي تبديل» —
/// تبقى قابلة للاختبار في ران واحد، مش محتاجة بناء release.
enum SupabaseTarget {

    /// اللي التطبيق بيستخدمه فعلًا: العنوان، المفتاح العام، وهل ده مشروع تاني ولا الإنتاج.
    struct Resolved: Equatable {
        let url: URL
        let anonKey: String
        /// true لما العنوان جاي من تبديل محلي، مش من `Config`
        let isOverride: Bool
        /// اسم قصير يبان في الإعدادات: `rooooavlrrlveuznoxul` أو ref المشروع التاني
        let label: String
    }

    /// الإنتاج: نفس القيم اللي في `Config.swift:6-7`، من غير أي تغيير عليها.
    static var production: Resolved {
        Resolved(url: Config.supabaseURL, anonKey: Config.anonKey, isOverride: false,
                 label: ref(of: Config.supabaseURL))
    }

    /// القرار كله في سطر واحد: `allowOverride == false` معناها الافتراضي، مهما كانت المدخلات.
    /// التبديل ما بيتقبلش غير بعنوان https سليم ومفتاح مش فاضي، وأي حاجة ناقصة بترجّع الافتراضي
    /// بدل ما التطبيق يفضل يحاول على عنوان نصّه.
    static func resolve(allowOverride: Bool, url text: String, key: String) -> Resolved {
        guard allowOverride else { return production }
        let trimmedURL = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty,
              let url = URL(string: trimmedURL),
              url.scheme?.lowercased() == "https",
              let host = url.host, host.contains(".") else { return production }
        return Resolved(url: url, anonKey: trimmedKey, isOverride: true, label: ref(of: url))
    }

    /// أول جزء من الـhost: `rooooavlrrlveuznoxul` من `rooooavlrrlveuznoxul.supabase.co`.
    static func ref(of url: URL) -> String {
        guard let host = url.host else { return url.absoluteString }
        return host.split(separator: ".").first.map(String.init) ?? host
    }

    /// السطر اللي بيظهر في نسخة الاختبار: على أنهي مشروع شغال، وهل هو الإنتاج ولا لأ.
    static func indicator(_ target: Resolved) -> String {
        target.isOverride
            ? "المشروع: " + target.label + " (مشروع تاني، مش الإنتاج)"
            : "المشروع: " + target.label + " (الإنتاج)"
    }

    #if DEBUG
    /// في نسخة الاختبار بس: التبديل متاح. القيمة دي هي اللي بتفرق بين النسختين.
    static let allowsOverride = true

    static let storedURLKey = "sufra.supabase.override.url"
    static let storedAnonKeyKey = "sufra.supabase.override.key"

    static var storedURL: String {
        UserDefaults.standard.string(forKey: storedURLKey) ?? ""
    }

    static var storedAnonKey: String {
        UserDefaults.standard.string(forKey: storedAnonKeyKey) ?? ""
    }

    /// اللي التطبيق بيستخدمه دلوقتي في نسخة الاختبار: التبديل لو متظبط وسليم، وإلا الإنتاج.
    static var current: Resolved {
        resolve(allowOverride: allowsOverride, url: storedURL, key: storedAnonKey)
    }

    static func save(url: String, anonKey: String) {
        UserDefaults.standard.set(url.trimmingCharacters(in: .whitespacesAndNewlines),
                                  forKey: storedURLKey)
        UserDefaults.standard.set(anonKey.trimmingCharacters(in: .whitespacesAndNewlines),
                                  forKey: storedAnonKeyKey)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: storedURLKey)
        UserDefaults.standard.removeObject(forKey: storedAnonKeyKey)
    }
    #else
    /// في الـrelease: مفيش تبديل، ومفيش تخزين محلي، ومفيش قراءة إعدادات. السطر ده هو كل اللي
    /// بيتجمّع — أي حاجة فوق جوّه `#if DEBUG` مش موجودة في النسخة اللي بتطلع للناس.
    static let allowsOverride = false

    static var current: Resolved { production }
    #endif
}
