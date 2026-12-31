#!/usr/bin/env python3
"""حارس ميجريشنز `hand_over`: نسخة واحدة سارية، والقديم تاريخ مش أساس.

الترتيب:
  2026-12-19_hand_over.sql            القديم — الـRPC بيكتب المستند جوّه (`save_data_v2`). **متجاوَز**.
  2026-12-22_hand_over_roles_only.sql  الجديد — الدور بس بيتحرك، والمستند بيتكتب من `push`.
                                      **ده المصدر الساري.**

الحارس بيمنع الرجوع للقديم بأربع طرق (نفس القائمة في `supabase/migrations/README.md`):
  ١. حد يعدّل القديم في مكانه عشان يبان حديث — بنثبّت الـmd5 بتاعه.
  ٢. حد يعيد تعريف `public.hand_over` في ميجريشن أحدث بالجسم القديم (ومعه `save_data_v2`).
  ٣. حد ينسخ جسم القديم في ملف جديد — أي ملف فيه `hand_over` + `save_data_v2` لازم يكون القديم.
  ٤. حد يمسح الميجريشن الجديد أو الـREADME — الأسماء المتوقعة جوّه السكربت، فالناقص بند أحمر باسمه.

والحارس نفسه هو المرجع: الأسماء المتوقعة جوّه السكربت (`OLD` · `NEW` · `README`)، وأي واحد ناقص
بند أحمر باسمه — مفيش استثناء لفرع قديم.
"""
import hashlib
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MIGRATIONS = os.path.join(os.path.dirname(HERE), 'supabase', 'migrations')

OLD = '2026-12-19_hand_over.sql'
# القاعدة دي بنفس نصها في supabase/migrations/README.md — مفيش نسختين من قاعدة واحدة
RULE = ('المصدر واحد: `hand_over` ليه ميجريشن ساري واحد، واسمه في `NEW` جوّه '
        '`Tools/migrations_check.py`. لو الدالة اتغيّرت، الميجريشن الجديد بياخد الاسم ده '
        'في الحارس والـREADME في نفس الكوميت، والقديم بيتوسم متجاوَز.')
NEW = '2026-12-22_hand_over_roles_only.sql'
# الخط البصمة للقديم: أي تعديل عليه بيخلّي «القديم» يبان نسخة حديثة، وده اللي بيمنعه الحارس
OLD_MD5 = 'e9f752289410f10e57f5ac8cd7ac7f2b'

DEFINES = re.compile(r'create\s+or\s+replace\s+function\s+public\.hand_over\b', re.I)
DOLLAR = re.compile(r'\$([A-Za-z_][A-Za-z_0-9]*)?\$')


def unbalanced_dollar_quote(text):
    """None لو كل بلوك `$tag$` مقفول بنفس الوسم وفي مكانه، أو جملة بتقول المشكلة وفين.

    `$$` جوه تعليق `--` بيقفل البلوك برضه: Postgres بيقرا الـdollar-quote حرفيًا وما بيشوفش
    التعليق جواه. ميجريشن ٢٨٩ج كان فيه `AS $$` جوه تعليق، فجسم الـDO اتقفل في نص التعليق
    والملف وقع على `42601 syntax error`. الفحص ده بيلقطها قبل ما حد يشغّل الملف.
    """
    i, n, line = 0, len(text), 1
    open_tag, open_line = None, 0
    while i < n:
        ch = text[i]
        if ch == '\n':
            line += 1
            i += 1
            continue
        if text.startswith('--', i):
            j = text.find('\n', i)
            end = n if j < 0 else j
            if open_tag and open_tag in text[i:end]:
                return ('a `%s` inside a `--` comment on line %d closes the block that opened '
                        'on line %d' % (open_tag, line, open_line))
            i = end
            continue
        if text.startswith('/*', i):
            j = text.find('*/', i)
            if j < 0:
                return 'a `/*` on line %d is never closed' % line
            if open_tag and open_tag in text[i:j]:
                return ('a `%s` inside a `/* */` comment on line %d closes the block that opened '
                        'on line %d' % (open_tag, line, open_line))
            line += text[i:j].count('\n')
            i = j + 2
            continue
        if ch == "'":
            j = i + 1
            while j < n:
                if text[j] == "'":
                    if j + 1 < n and text[j + 1] == "'":
                        j += 2
                        continue
                    break
                j += 1
            line += text[i:j].count('\n')
            i = j + 1
            continue
        if ch == '$':
            m = DOLLAR.match(text, i)
            if m:
                tag = m.group(0)
                if open_tag is None:
                    open_tag, open_line = tag, line
                    i = m.end()
                    continue
                if tag == open_tag:
                    open_tag = None
                    i = m.end()
                    continue
                # وسم تاني جوه بلوك مفتوح: بلوك متداخل مش مسموح في نفس الملف
                return ('a `%s` on line %d opens inside the `%s` block that opened on line %d'
                        % (tag, line, open_tag, open_line))
        i += 1
    if open_tag:
        return 'the `%s` block opened on line %d is never closed' % (open_tag, open_line)
    return None


def read(name, where=None):
    path = os.path.join(where or MIGRATIONS, name)
    with open(path, encoding='utf-8') as fh:
        return fh.read()


def sql_only(text):
    """الكلام في التعليقات مش كود: الميجريشن الجديد بيشرح إنه شال `save_data_v2`، وده مش نداء ليه."""
    return '\n'.join(line.split('--', 1)[0] for line in text.splitlines())


def md5(name, where=None):
    path = os.path.join(where or MIGRATIONS, name)
    with open(path, 'rb') as fh:
        return hashlib.md5(fh.read()).hexdigest()


README = 'README.md'

# ── كل ميجريشن جديد لازم يكون له صف في الـREADME وسيناريو في الـfixtures ─────────────
# القاعدة من ٢٠٢٦-١٢-٣١ ورايح: الميجريشنات الأقدم اتكتبت قبل القاعدة ومش داخلة فيها.
# الخريطة جوّه الحارس نفسه (زي `NEW`)، مش استنتاج من اسم الملف: السيناريو ممكن يغطي أكتر من
# ميجريشن (الدفعة الواحدة ليها ملف سيناريو واحد)، والاسم في الـREADME هو اللي بيتحقق.
SCENARIO_RULE_FROM = '2026-12-31'
SCENARIOS = {
    '2026-12-31_294_strict_active_status.sql': '2026-12-31_opening_guard_scenarios.sql',
    '2026-12-31_295_opening_balance_guard.sql': '2026-12-31_opening_guard_scenarios.sql',
    '2026-12-31_296_push_subs_lockdown.sql': '2026-12-31_security_batch_scenarios.sql',
    '2026-12-31_297_recovery_attempt_scope.sql': '2026-12-31_security_batch_scenarios.sql',
    '2026-12-31_298_battalion_scope_fixes.sql': '2026-12-31_security_batch_scenarios.sql',
    '2026-12-31_299_anon_grants_hygiene.sql': '2026-12-31_security_batch_scenarios.sql',
}


def check(where=None, old=OLD, new=NEW, readme=README):
    """الحكم على مجلد ميجريشنز. المعاملات بتتغيّر في الامتحان عشان الحالة المستقبلية تتجرّب."""
    where = where or MIGRATIONS
    findings = []
    # الحارس نفسه هو المرجع: الأسماء المتوقعة جوّه السكربت، مش وجود ملف تاني كدليل.
    # (قبل كده كان بيسكت لو الملف والـREADME اتمسحوا مع بعض.)
    for name in (old, new, readme):
        if not os.path.exists(os.path.join(where, name)):
            findings.append('%s: expected migration file is missing' % name)
    if findings:
        return findings
    current = sql_only(read(new, where))
    if not DEFINES.search(current):
        findings.append('%s: the current hand_over migration does not define public.hand_over' % new)
    if 'save_data_v2' in current:
        findings.append('%s: the current hand_over migration writes the document again (save_data_v2)' % new)

    if not os.path.exists(os.path.join(where, old)):
        findings.append('%s: the superseded hand_over migration is gone; history is not rewritten' % old)
    elif md5(old, where) != OLD_MD5:
        findings.append('%s: the superseded migration was edited (md5 %s, expected %s) — '
                        'the new body belongs in %s' % (old, md5(old, where), OLD_MD5, new))

    text = read(readme, where)
    if new not in text:
        findings.append('%s: does not name %s as the source of hand_over' % (readme, new))
    if 'متجاوَز' not in text:
        findings.append('%s: does not mark the superseded migration as superseded (متجاوَز)' % readme)

    for name in sorted(os.listdir(where)):
        if not name.endswith('.sql') or name == old or name == new:
            continue
        body = sql_only(read(name, where))
        if DEFINES.search(body) and 'save_data_v2' in body:
            findings.append('%s: redefines hand_over with the superseded body (save_data_v2) — %s'
                            % (name, RULE))
        elif DEFINES.search(body) and name > new:
            findings.append('%s: redefines hand_over after %s — %s' % (name, new, RULE))

    # كل ملف: أي `$tag$` ما اتقفلش = الملف مش هيتنفّذ، والمشكلة بتظهر وقت التطبيق مش هنا
    for name in sorted(os.listdir(where)):
        if not name.endswith('.sql'):
            continue
        bad = unbalanced_dollar_quote(read(name, where))
        if bad is not None:
            findings.append('%s: %s — the file will not run as written' % (name, bad))

    findings.extend(check_new_migrations(where))
    findings.extend(check_fixtures(where))
    return findings



def check_new_migrations(where=None):
    """كل ميجريشن جديد: اسمه في الـREADME، وله سيناريو مسجّل موجود في `fixtures`."""
    findings = []
    mig = where or MIGRATIONS
    fixtures = os.path.join(os.path.dirname(mig), 'fixtures')
    try:
        readme = read(README, mig)
    except OSError:
        return ['%s: missing — a new migration cannot be checked without it' % README]
    for name in sorted(os.listdir(mig)):
        if not name.endswith('.sql') or name < SCENARIO_RULE_FROM:
            continue
        if '`%s`' % name not in readme:
            findings.append('%s: new migration is not named in %s' % (name, README))
        scenario = SCENARIOS.get(name)
        if not scenario:
            findings.append('%s: no scenario registered in SCENARIOS of Tools/migrations_check.py'
                            % name)
        elif not os.path.exists(os.path.join(fixtures, scenario)):
            findings.append('%s: scenario %s is not in supabase/fixtures' % (name, scenario))
    return findings


def check_fixtures(where=None):
    """الملف اللي في `supabase/fixtures` ومحدش بيستخدمه: سيناريو مدفون.

    القاعدة على ملفات السيناريو من `SCENARIO_RULE_FROM` ورايح: كل واحد لازم يكون مسجّل في
    `SCENARIOS` (يعني ميجريشن بيشاور عليه) أو مذكور بالاسم في الـREADME. الأقدم برّه القاعدة.
    """
    findings = []
    mig = where or MIGRATIONS
    fixtures = os.path.join(os.path.dirname(mig), 'fixtures')
    if not os.path.isdir(fixtures):
        return findings
    try:
        readme = read(README, mig)
    except OSError:
        return ['%s: missing — a fixture cannot be checked without it' % README]
    used = set(SCENARIOS.values())
    for name in sorted(os.listdir(fixtures)):
        if not name.endswith('.sql') or name < SCENARIO_RULE_FROM:
            continue
        if name in used or ('`%s`' % name) in readme:
            continue
        findings.append('%s: fixture is not used by any migration in SCENARIOS and is not named in %s'
                        % (name, README))
    return findings


def main():
    findings = check()
    for line in findings:
        print(line)
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())

