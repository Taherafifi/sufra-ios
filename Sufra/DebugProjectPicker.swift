#if DEBUG
import SwiftUI

/// لوحة نسخة الاختبار: بتقول على أنهي مشروع التطبيق شغال، وبتسمح تبدّل العنوان والمفتاح العام
/// لمشروع تاني من غير ما حد يكتبهم في الكود.
///
/// الملف كله جوّه `#if DEBUG`، فنسخة الـrelease مابتعرفش اللوحة دي أصلًا — لا الشكل ولا الحقول
/// ولا التخزين. القيم بتتحفظ محليًا على الجهاز (`UserDefaults`) وبتتقرا في `SupabaseTarget.current`.
struct DebugProjectPicker: View {
    @State private var url = SupabaseTarget.storedURL
    @State private var key = SupabaseTarget.storedAnonKey
    @State private var note = ""

    private var active: SupabaseTarget.Resolved { SupabaseTarget.current }

    var body: some View {
        KitSection("المشروع (نسخة الاختبار)") {
            Text(SupabaseTarget.indicator(active))
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(active.isOverride ? Theme.terra : Theme.muted)
                .listRowBackground(Theme.card)
                .accessibilityIdentifier("settings.project")

            TextField("عنوان المشروع (https://…supabase.co)", text: $url)
                .font(.system(size: 12))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .listRowBackground(Theme.card)
                .accessibilityIdentifier("settings.projectURL")

            TextField("المفتاح العام (anon)", text: $key)
                .font(.system(size: 12))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .listRowBackground(Theme.card)
                .accessibilityIdentifier("settings.projectKey")

            Button("استخدم المشروع ده") {
                // الفحص قبل الحفظ: قيمة غلط مابتتخزنش، والسبب بيتقال بالعربي تحت الزرار
                if let problem = SupabaseTarget.save(url: url, anonKey: key) {
                    note = problem
                } else {
                    note = "بقى شغال على " + SupabaseTarget.current.label
                        + ". اقفل التطبيق وافتحه تاني عشان الاتصالات الجديدة تاخد العنوان الجديد."
                }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Theme.terra)
            .buttonStyle(.borderless)
            .listRowBackground(Theme.card)
            .accessibilityIdentifier("settings.projectSave")

            Button("رجّع الإنتاج") {
                SupabaseTarget.clear()
                url = ""
                key = ""
                note = "التطبيق رجع على الإنتاج. اقفل التطبيق وافتحه تاني."
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Theme.red)
            .buttonStyle(.borderless)
            .listRowBackground(Theme.card)
            .accessibilityIdentifier("settings.projectClear")

            if !note.isEmpty {
                Text(note)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
                    .accessibilityIdentifier("settings.projectNote")
            }

            Text("اللوحة دي موجودة في نسخة الاختبار بس. النسخة اللي بتطلع للناس مابتشوفهاش ومابتشوفش القيم دي.")
                .font(.system(size: 10))
                .foregroundColor(Theme.muted)
                .listRowBackground(Theme.card)
        }
    }
}
#endif
