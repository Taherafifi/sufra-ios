#!/usr/bin/env python3
"""حارس ميجريشنز `hand_over`: نسخة واحدة سارية، والقديم تاريخ مش أساس.

الترتيب:
  2026-12-19_hand_over.sql            القديم — الـRPC بيكتب المستند جوّه (`save_data_v2`). **متجاوَز**.
  2026-12-22_hand_over_roles_only.sql  الجديد — الدور بس بيتحرك، والمستند بيتكتب من `push`.
                                      **ده المصدر الساري.**

الحارس بيقفل تلات طرق يرجع بيها القديم:
  ١. حد يعدّل القديم في مكانه عشان يبان حديث — بنثبّت الـmd5 بتاعه.
  ٢. حد يعيد تعريف `public.hand_over` في ميجريشن أحدث بالجسم القديم (ومعه `save_data_v2`).
  ٣. حد ينسخ جسم القديم في ملف جديد — أي ملف فيه `hand_over` + `save_data_v2` لازم يكون القديم.

ومابيتكلمش على فرع لسه ما فيهوش الميجريشن الجديد: الفرع اللي قبل التسجيل مش غلطان.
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


def read(name):
    path = os.path.join(MIGRATIONS, name)
    with open(path, encoding='utf-8') as fh:
        return fh.read()


def sql_only(text):
    """الكلام في التعليقات مش كود: الميجريشن الجديد بيشرح إنه شال `save_data_v2`، وده مش نداء ليه."""
    return '\n'.join(line.split('--', 1)[0] for line in text.splitlines())


def md5(name):
    path = os.path.join(MIGRATIONS, name)
    with open(path, 'rb') as fh:
        return hashlib.md5(fh.read()).hexdigest()


README = 'README.md'


def check():
    findings = []
    # الحارس نفسه هو المرجع: الأسماء المتوقعة جوّه السكربت، مش وجود ملف تاني كدليل.
    # (قبل كده كان بيسكت لو الملف والـREADME اتمسحوا مع بعض.)
    for name in (OLD, NEW, README):
        if not os.path.exists(os.path.join(MIGRATIONS, name)):
            findings.append('%s: expected migration file is missing' % name)
    if findings:
        return findings
    new = sql_only(read(NEW))
    if not DEFINES.search(new):
        findings.append('%s: the current hand_over migration does not define public.hand_over' % NEW)
    if 'save_data_v2' in new:
        findings.append('%s: the current hand_over migration writes the document again (save_data_v2)' % NEW)

    if not os.path.exists(os.path.join(MIGRATIONS, OLD)):
        findings.append('%s: the superseded hand_over migration is gone; history is not rewritten' % OLD)
    elif md5(OLD) != OLD_MD5:
        findings.append('%s: the superseded migration was edited (md5 %s, expected %s) — '
                        'the new body belongs in %s' % (OLD, md5(OLD), OLD_MD5, NEW))

    readme = read(README)
    if NEW not in readme:
        findings.append('%s: does not name %s as the source of hand_over' % (README, NEW))
    if 'متجاوَز' not in readme:
        findings.append('%s: does not mark the superseded migration as superseded (متجاوَز)' % README)

    for name in sorted(os.listdir(MIGRATIONS)):
        if not name.endswith('.sql') or name == OLD or name == NEW:
            continue
        text = sql_only(read(name))
        if DEFINES.search(text) and 'save_data_v2' in text:
            findings.append('%s: redefines hand_over with the superseded body (save_data_v2) — %s'
                            % (name, RULE))
        elif DEFINES.search(text) and name > NEW:
            findings.append('%s: redefines hand_over after %s — %s' % (name, NEW, RULE))
    return findings


def main():
    findings = check()
    for line in findings:
        print(line)
    return 1 if findings else 0


if __name__ == '__main__':
    sys.exit(main())
