#!/usr/bin/env python3
"""بيولّد `SufraUITests/Door5ItemCatalog.swift` و`SufraTests/Door5ItemCatalog.swift` من المانيفست.

المصدر: `evidence/door5/manifest-1185.csv` (١١٨٥ معرّفًا). الملف المولّد فيه:
- كتالوج (id → file:line → نص البند) عشان التست يطبع معرّف البند مش موقعه بس.
- طابع `ITEMS44-ITEM <id> <file>:<line> PASS|FAIL|SKIP <...>` مرة واحدة لكل معرّف،
  وتكرار نفس البند بيتطبع `ITEMS44-ITEM-REPEAT` عشان مايبقاش سطرين لنفس المعرّف.

التشغيل من جذر الريبو: python3 evidence/door5/tools/gen_item_catalog.py
"""
import csv, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
MANIFEST = os.path.join(ROOT, 'evidence/door5/manifest-1185.csv')
TARGETS = [os.path.join(ROOT, 'SufraUITests/Door5ItemCatalog.swift'),
           os.path.join(ROOT, 'SufraTests/Door5ItemCatalog.swift')]

HEAD = '''import Foundation

/// كتالوج معرّفات البنود + طابع سطر الدليل بصيغة المعرّف.
///
/// **ملف مولّد** من `evidence/door5/manifest-1185.csv` بـ`evidence/door5/tools/gen_item_catalog.py`.
/// متعدّلش بإيدك: أي تعديل بيتكتب فوقه، والمانيفست هو المصدر.
///
/// كل بند في السجل له معرّف واحد، والدليل بيطبع سطر واحد لكل معرّف:
///     ITEMS44-ITEM <id> <file>:<line> PASS|FAIL|SKIP <النص أو سبب التوقف>
/// التكرار (نفس البند في نفس التست لأكتر من شخص) بيتطبع `ITEMS44-ITEM-REPEAT` عشان مايبقاش
/// سطرين لنفس المعرّف، إلا لو النتيجة اختلفت — ساعتها التعارض بيطلع سطر ITEM تاني ويبان في الفحص.
enum Door5ItemCatalog {

    /// id \\t file \\t line \\t text — سطر لكل بند من الـ١١٨٥.
    static let table = """
__TABLE__
"""

    static let byKey: [String: [(String, String)]] = {
        var out: [String: [(String, String)]] = [:]
        for row in table.split(separator: "\\n", omittingEmptySubsequences: true) {
            let parts = row.split(separator: "\\t", maxSplits: 3, omittingEmptySubsequences: false)
            guard parts.count == 4 else { continue }
            let key = "\\(parts[1]):\\(parts[2])"
            out[key, default: []].append((String(parts[0]), String(parts[3])))
        }
        return out
    }()

    static func norm(_ s: String) -> String {
        s.split(whereSeparator: { $0 == " " || $0 == "\\n" || $0 == "\\t" })
            .joined(separator: " ")
    }

    /// معرّف البند من (ملف، سطر، نص). لو المفتاح مش في الكتالوج بيرجع `UNMAPPED` —
    /// وساعتها الفحص `verify_1185.py` بيرصده كمعرّف غريب، مش بيعدّيه.
    static func id(file: String, line: Int, text: String) -> String {
        let key = "\\(file):\\(line)"
        guard let cands = byKey[key] else { return "UNMAPPED" }
        if cands.count == 1 { return cands[0].0 }
        let t = norm(text)
        if let hit = cands.first(where: { norm($0.1) == t }) { return hit.0 }
        if let hit = cands.first(where: { norm($0.1).hasPrefix(t) || t.hasPrefix(norm($0.1)) }) { return hit.0 }
        if let hit = cands.first(where: { norm($0.1).contains(t) || t.contains(norm($0.1)) }) { return hit.0 }
        return "UNMAPPED"
    }

    /// كل معرّفات المفتاح (ملف، سطر) — واحد أو أكتر. المفتاح المشترك بين بندين بيرجع الاتنين،
    /// والـskip بيستخدمها عشان مايسيبش بند من غير سطر لما النص مايفرّقش بينهم.
    static func ids(file: String, line: Int) -> [String] {
        (byKey["\(file):\(line)"] ?? []).map { $0.0 }
    }
}

/// بيطبع سطر الدليل بالمعرّف، مرة واحدة لكل معرّف.
enum Door5ItemPrinter {

    private static var seen: [String: Bool] = [:]

    static func line(file: String, line: Int, text: String, ok: Bool) {
        let id = Door5ItemCatalog.id(file: file, line: line, text: text)
        if let prev = seen[id] {
            if prev == ok {
                // بادئة REPEAT مالهاش «ITEM» جواها: verify_1185.py بيعتبر أي سطر فيه
                // ITEMS44-ITEM ومش بالصيغة الكاملة «سطر مشوّه»، والتكرار مش سطر دليل.
                print("ITEMS44-REPEAT \\(id) \\(ok ? "PASS" : "FAIL") \\(text)")
                return
            }
            // تعارض على نفس البند: بيطلع سطر ITEM تاني عشان الفحص يشوفه، مش يتخفي.
            print("ITEMS44-ITEM \\(id) \\(file):\\(line) \\(ok ? "PASS" : "FAIL") \\(text)")
            seen[id] = prev && ok
            return
        }
        seen[id] = ok
        print("ITEMS44-ITEM \\(id) \\(file):\\(line) \\(ok ? "PASS" : "FAIL") \\(text)")
    }

    static func skip(file: String, line: Int, reason: String, itemText: String? = nil) {
        let picked = Door5ItemCatalog.id(file: file, line: line, text: itemText ?? reason)
        // مفتاح مشترك بين بندين (زي MonitorView.swift:283 «خطأ» و«ملاحظة عادية»): السبب مش نص
        // البند، فالبحث بيرجع UNMAPPED — وساعتها بنطبع سطر لكل بند على نفس المفتاح بدل ما البند
        // يضيع من الفحص. الصف اللي اتوقف هو نفس السطر في الكود، فالسبب واحد للاتنين.
        let targets = picked == "UNMAPPED" ? Door5ItemCatalog.ids(file: file, line: line) : [picked]
        if targets.isEmpty {
            print("ITEMS44-ITEM UNMAPPED \\(file):\\(line) SKIP \\(reason)")
            return
        }
        for id in targets {
            if seen[id] != nil { continue }
            seen[id] = false
            print("ITEMS44-ITEM \\(id) \\(file):\\(line) SKIP \\(reason)")
        }
    }
}
'''


def esc(s):
    return s.replace('\\', '\\\\').replace('"', '\\"').replace('\t', ' ').replace('\n', ' ').replace('\r', ' ')


def main():
    rows = list(csv.DictReader(open(MANIFEST, encoding='utf-8-sig')))
    table = '\n'.join(f"{r['id']}\t{esc(r['file'])}\t{r['line']}\t{esc(r['text'])}" for r in rows)
    body = HEAD.replace('__TABLE__', table)
    for path in TARGETS:
        open(path, 'w', encoding='utf-8').write(body)
    print(f'wrote {len(TARGETS)} files, {len(rows)} items')


if __name__ == '__main__':
    main()
