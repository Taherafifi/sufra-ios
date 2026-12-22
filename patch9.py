# -*- coding: utf-8 -*-
import io, sys

def edit(path, pairs):
    with io.open(path, encoding='utf-8') as f:
        s = f.read()
    for old, new in pairs:
        n = s.count(old)
        if n != 1:
            print("ANCHOR FAIL %s count=%d" % (path, n))
            print(old[:300])
            sys.exit(1)
        s = s.replace(old, new)
    with io.open(path, 'w', encoding='utf-8') as f:
        f.write(s)
    print("ok", path)

# ---------- 1. الشكل المعتمد: push بيكتب المستند، وبعده الـRPC ينقل الدور ----------
edit('Sufra/AppModelDoc.swift', [(
"""        case .transfer(let userID):
            return await handOver(docJSON, to: userID)
        }
    }""",
"""        case .transfer(let userID):
            // الشكل المعتمد (قرار الناظر 8:02ص، وبريف #efhihn): **المستند بيتكتب من `push`** —
            // بالختم والحرّاس وتحقق النسخة — وبعدها الـRPC بينقل الدور بس.
            //
            // **المخالفة المسجّلة بالاسم:** جسم `hand_over` على السيرفر لسه بيكتب المستند، ومفيش
            // عندنا وصول لتعديله. فاللي بيحصل دلوقتي إن المستند بيتكتب مرتين بنفس المحتوى: مرة
            // من `push` (ودي اللي عليها الختم والحرّاس)، ومرة جوه الـRPC اللي بياخد نفس المستند
            // المكتوب. البند ما يتقفلش غير لما جسم الدالة يتراجع عند الناظر (شرط #x4iohy).
            await push(docJSON, expectedVersion: version)
            guard error == nil else { return false }
            return await handOver(docJSON, to: userID)
        }
    }""")])

# ---------- 2. خطوة معتمدة قابلة للاختبار ----------
edit('Sufra/Handover.swift', [(
"""    /// What a handover on the screen actually does.
    enum Route: Equatable {""",
"""    /// الخطوات اللي التسليم بيمشي عليها، بالترتيب — الشكل المعتمد في بريف `#efhihn`:
    /// **مفيش كتابة مستند من برّه `push`**. التسليم بيبدأ بكتابة المستند من الباب (الختم والحرّاس
    /// وتحقق النسخة)، وبعدها نقل الدور. الحالات اللي مش نقل مسؤولية بتقف عند الكتابة.
    enum Step: Equatable {
        case writeDocument
        case moveRole
    }

    static func steps(_ route: Route) -> [Step] {
        switch route {
        case .documentOnly: return [.writeDocument]
        case .transfer: return [.writeDocument, .moveRole]
        }
    }

    /// What a handover on the screen actually does.
    enum Route: Equatable {""")])

# ---------- 3. البوابة ----------
edit('tools/gate/files.txt', [(
"""SufraTests/MonthCorrectionTests.swift""",
"""SufraTests/HandoverStepsTests.swift
SufraTests/MonthCorrectionTests.swift""")])
