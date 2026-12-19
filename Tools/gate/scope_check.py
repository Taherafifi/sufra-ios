#!/usr/bin/env python3
"""Cross-file private calls: the build error the gate could not see.

Swift's `private` is scoped to the file, not the type. A method declared `private func f()` in
`AppModel.swift` and called from `AppModelDoc.swift` compiles nowhere — and neither the gate (which
does not compile those files) nor `swiftc -parse` (which does not resolve names) catches it. That is
exactly how `cannot find 'http' in scope` and, before it, a private `sendRaw` reach the run.

Four static checks: three are build errors the gate and `swiftc -parse` both miss, and one keeps the
migration saying what the app says:

1. **A private function called from another file.** `private`/`fileprivate` is scoped to the file, not
   the type, so a `private func` in `AppModel.swift` called from `AppModelDoc.swift` compiles nowhere.
2. **A top-level type declared twice.** A new `enum Handover` beside the existing `struct Handover`
   made every use ambiguous and the whole target failed to build (run #190).
3. **A bare `error = …` inside a `catch`.** Swift binds the thrown error to `error` there, so the
   assignment hits the constant, not `self.error` — `cannot assign to value: 'error' is immutable`.

4. **The handover migration and `HandoverTransfer.rolesAfter` disagree.** The role change lives in
   SQL and the sentence on the screen is built in Swift, so nothing fails when one is edited alone.
   The check pins the migration to the rule: the caller becomes `officer`, the recipient `owner`,
   and nothing else in the file updates `members.role`.

**Scope, honestly:** only the `AppModel` split is checked. Scanning every file produced eleven hits
and every one was a false positive — `row(`, `content(`, `meal(` are common method names called on
other types. `AppModel` is where the app is split across nine files and where the build errors came
from, so that is where the check earns its keep; widening it needs a real parser, not a regex.

Exit 1 and print the list when it finds one. Run from the repo root.
"""
import glob
import os
import re
import sys


def functions(path):
    """(declared names, private names) for one file."""
    src = open(path, encoding="utf-8").read()
    declared = set(re.findall(r"\bfunc\s+(\w+)", src))
    private = set(re.findall(r"\b(?:private|fileprivate)\s+func\s+(\w+)", src))
    return declared, private


def main():
    files = sorted(glob.glob("Sufra/*.swift"))
    owners_of_interest = [f for f in files if os.path.basename(f).startswith("AppModel")]
    if not files:
        print("مفيش ملفات Sufra/*.swift — شغّل من جذر الريبو", file=sys.stderr)
        return 2

    declared = {}
    private_in = {}
    for path in files:
        names, priv = functions(path)
        declared[os.path.basename(path)] = names
        if path not in owners_of_interest:
            continue
        for name in priv:
            private_in.setdefault(name, set()).add(os.path.basename(path))

    problems = []
    for name, owners in sorted(private_in.items()):
        pattern = re.compile(r"(?<![\w.])" + re.escape(name) + r"\s*\(")
        for path in files:
            base = os.path.basename(path)
            if base in owners:
                continue
            if name in declared[base]:
                continue  # the file has its own function with the same name
            src = open(path, encoding="utf-8").read()
            if pattern.search(src):
                problems.append((name, ", ".join(sorted(owners)), base))

    # ٢) نوع على المستوى الأعلى معرّف مرتين
    decls = {}
    for path in files:
        src = open(path, encoding="utf-8").read()
        # عمود صفر بس: الأنواع المتداخلة (private enum K جوّه نوع) قانونية ومش تعارض
        for m in re.finditer(r"^(?:public |internal |private |fileprivate )?(?:final )?(?:struct|enum|class|protocol|actor)\s+(\w+)",
                             src, re.M):
            decls.setdefault(m.group(1), set()).add(os.path.basename(path))
    for name, where in sorted(decls.items()):
        if len(where) > 1:
            problems.append((name, ", ".join(sorted(where)), "معرّف مرتين — الاستخدام هيبقى غامض"))

    # ٣) `error =` جوّه catch: بيكتب في المتغيّر اللي Swift بيربطه بالخطأ، مش في self.error
    for path in files:
        lines = open(path, encoding="utf-8").read().split("\n")
        depth = 0
        in_catch = []
        for i, line in enumerate(lines, 1):
            # `} catch {` بيفتح ويقفل قوس على نفس السطر، فالعمق اللي بيدخل بيه هو اللي بعد السطر
            opens = bool(re.search(r"\bcatch\b[^\n]*\{", line))
            depth += line.count("{") - line.count("}")
            if opens:
                in_catch.append(depth)
            while in_catch and depth < in_catch[-1]:
                in_catch.pop()
            if in_catch and re.match(r"\s*error\s*=[^=]", line):
                problems.append(("error", os.path.basename(path), f"سطر {i}: `error =` جوّه catch — لازم self.error"))

    # ٤) الميجريشن والدالة بيتقالوا نفس الحاجة: اللي سلّم officer، والمستلم owner، ومفيش صف تالت
    migration = "supabase/migrations/2026-12-19_hand_over.sql"
    if os.path.exists(migration):
        sql = open(migration, encoding="utf-8").read()
        role_updates = re.findall(r"update\s+public\.members\s+set\s+role\s*=\s*'(\w+)'\s*where\s+([^;]+);", sql, re.I)
        expected = [("officer", "user_id = auth.uid()"), ("owner", "user_id = p_to")]
        got = [(r, re.sub(r"\s+", " ", w).strip()) for r, w in role_updates]
        if got != expected:
            problems.append(("hand_over", migration,
                             "الدور لازم يكون " + str(expected) + " ولقيت " + str(got)))

    if problems:
        print("فحص النطاق لقى حاجات مش هتجمّع:")
        for name, owners, user in problems:
            print(f"  {name}  |  {owners}  |  {user}")
        return 1
    print(f"الفحص سليم: {len(private_in)} دالة private، {len(decls)} نوع، ومفيش `error =` جوّه catch، "
          "والميجريشن بيقول نفس اللي الكود بيقوله")
    return 0


if __name__ == "__main__":
    sys.exit(main())
