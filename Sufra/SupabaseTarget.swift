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
              isSupabaseHost(url.host) else { return production }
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

    /// مشروع Supabase بس: `<ref>.supabase.co`. أي عنوان تاني مش مشروع، ومش بنحفظه.
    static func isSupabaseHost(_ host: String?) -> Bool {
        guard let h = host?.lowercased() else { return false }
        let suffix = ".supabase.co"
        guard h.hasSuffix(suffix) else { return false }
        let ref = String(h.dropLast(suffix.count))
        return !ref.isEmpty && ref.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
    }

    /// دور المفتاح من غير أي تحقق من التوقيع: التطبيق مش جهة تتحقق، هو بس بيمنع لصق قيمة غلط.
    /// المفتاح لازم يبقى JWT بتلات أجزاء، وجزء البيانات فيه `role`.
    static func jwtRole(_ token: String) -> String? {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, !parts[1].isEmpty else { return nil }
        guard let data = base64url(parts[1]),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let role = object["role"] as? String else { return nil }
        return role
    }

    /// فك ترميز جزء JWT (base64url، من غير حشو).
    static func base64url(_ segment: Substring) -> Data? {
        var text = String(segment)
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while text.count % 4 != 0 { text += "=" }
        return Data(base64Encoded: text)
    }

    /// الرفض قبل الحفظ: بيرجّع السبب بالعربي، أو nil لو العنوان والمفتاح شكلهم صح.
    ///
    /// الفحص هنا **قبل** التخزين، مش بعد ما التطبيق يقع: عنوان مش مشروع أو مفتاح مش anon بيتقال
    /// عليه بالعربي ومابيتحفظش أصلًا. مفيش تحقق من التوقيع — التطبيق مش جهة تتحقق، هو بيمنع الغلط.
    static func saveProblem(url text: String, key: String) -> String? {
        let trimmedURL = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else { return "اكتب عنوان المشروع الأول." }
        guard let url = URL(string: trimmedURL), url.scheme?.lowercased() == "https" else {
            return "العنوان لازم يبدأ بـhttps://"
        }
        guard isSupabaseHost(url.host) else {
            return "العنوان ده مش مشروع Supabase. الشكل الصح: https://<ref>.supabase.co"
        }
        guard !trimmedKey.isEmpty else { return "اكتب المفتاح العام (anon)." }
        guard let role = jwtRole(trimmedKey) else {
            return "المفتاح ده مش مفتاح Supabase (مش JWT بتلات أجزاء). هاته من Project Settings ← API ← anon public."
        }
        guard role == "anon" else {
            return "المفتاح ده دوره \"" + role + "\"، مش anon. متحطش مفتاح service_role في التطبيق."
        }
        return nil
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

    /// بيحفظ بس لو الفحص عدّى، وبيرجّع سبب الرفض لو لأ — قيمة غلط مابتتخزنش أصلًا.
    @discardableResult
    static func save(url: String, anonKey: String) -> String? {
        if let problem = saveProblem(url: url, key: anonKey) { return problem }
        UserDefaults.standard.set(url.trimmingCharacters(in: .whitespacesAndNewlines),
                                  forKey: storedURLKey)
        UserDefaults.standard.set(anonKey.trimmingCharacters(in: .whitespacesAndNewlines),
                                  forKey: storedAnonKeyKey)
        return nil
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
