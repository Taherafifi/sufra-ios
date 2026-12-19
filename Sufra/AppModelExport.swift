import Foundation

/// تنزيل بيانات العضو المفصول.
///
/// القراءة مش من جداول الكتيبة: بعد الإزالة RLS بتمنع كل قراءة كتيبة، وصف `members` نفسه بيتشال.
/// فالبيانات بتيجي من `my_export()` — دالة على السيرفر بتقرا تسويته وتوصل منها للكتيبة وترجّع
/// سطوره هو بس. التطبيق بيكتب الملفين من الرد ده، ومش بيعرض أي بيانات على الشاشة.
extension AppModel {

    struct ExportFiles {
        let urls: [URL]
        let problem: String?
    }

    struct BattalionList {
        let items: [MemberExport.Battalion]
        let problem: String?
    }

    /// الكتائب اللي كان فيها. الاسم والمعرّف بس — قائمة اختيار، مش بيانات.
    func exportBattalions() async -> BattalionList {
        guard let s = session else {
            return BattalionList(items: [], problem: "سجّل الدخول الأول.")
        }
        if s.access == "demo" {
            return BattalionList(items: [], problem: "التصدير مش متاح في النسخة التجريبية.")
        }
        do {
            let data = try await sendTeam(path: "/rest/v1/rpc/my_export_battalions",
                                          method: "POST", body: [:], token: s.access)
            let items = (try? JSONDecoder().decode([MemberExport.Battalion].self, from: data)) ?? []
            return BattalionList(items: items, problem: nil)
        } catch {
            let text = (error as? ApiError)?.message ?? ""
            return BattalionList(items: [],
                                 problem: text.isEmpty ? "مش عارفين نجيب كتائبك. جرّب تاني." : text)
        }
    }

    func exportMyData(battalionID: String) async -> ExportFiles {
        guard let s = session else {
            return ExportFiles(urls: [], problem: "سجّل الدخول الأول.")
        }
        if s.access == "demo" {
            return ExportFiles(urls: [], problem: "التصدير مش متاح في النسخة التجريبية.")
        }
        do {
            let data = try await sendTeam(path: "/rest/v1/rpc/my_export", method: "POST",
                                          body: ["p_battalion": battalionID], token: s.access)
            let response = try JSONDecoder().decode(MemberExport.Response.self, from: data)
            let package = MemberExport.assemble(response)
            let urls = MemberExport.writeFiles(package, in: FileManager.default.temporaryDirectory)
            guard urls.count == 2 else {
                return ExportFiles(urls: [], problem: "الملفات ما اتكتبتش على الجهاز. جرّب تاني.")
            }
            return ExportFiles(urls: urls, problem: nil)
        } catch {
            let text = (error as? ApiError)?.message ?? ""
            if text.contains("no_record") {
                return ExportFiles(urls: [], problem: "مفيش تسوية مسجلة على حسابك، فمفيش بيانات نصدّرها.")
            }
            if text.contains("no_document") {
                return ExportFiles(urls: [], problem: "مستند الكتيبة مش موجود، فمفيش بيانات نصدّرها.")
            }
            if text.contains("not_authenticated") {
                return ExportFiles(urls: [], problem: "الجلسة انتهت. سجّل الدخول تاني.")
            }
            return ExportFiles(urls: [], problem: text.isEmpty ? "التصدير ما نجحش. جرّب تاني." : text)
        }
    }
}
