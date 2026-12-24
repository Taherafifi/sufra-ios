#!/usr/bin/env python3
"""امتحان سلوك لحارس الميجريشنز — الحالة المستقبلية، مش الحالة الحالية.

القاعدة اللي بيثبتها: **المصدر واحد، واسمه في الحارس**. ميجريشن أحدث بيعيد تعريف `hand_over`
بيعدّي بس لو الاسم المتوقع (`NEW`) والـREADME اتحدّثوا **معاه** في نفس الكوميت؛ من غير التحديث
بيقع. من غير الامتحان ده، القاعدة كلام في README مش سلوك في السكربت.

    python3 Tools/tests/test_migrations_check.py
"""
import importlib.util
import os
import shutil
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
REPO = os.path.dirname(TOOLS)
MIGRATIONS = os.path.join(REPO, 'supabase', 'migrations')

OLD = '2026-12-19_hand_over.sql'
CURRENT = '2026-12-22_hand_over_roles_only.sql'
NEXT = '2026-12-23_hand_over_v3.sql'
README = 'README.md'

NEXT_BODY = """-- النسخة اللي بعدها: الدور بس، زي الحالية.
create or replace function public.hand_over(p_to uuid, p_base integer default null,
                                             p_data jsonb default null)
returns integer language plpgsql security definer set search_path = public, pg_temp
as $$ begin return 1; end; $$;
"""


def load_guard():
    spec = importlib.util.spec_from_file_location('migrations_check',
                                                  os.path.join(TOOLS, 'migrations_check.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class MigrationsGuardTests(unittest.TestCase):

    def setUp(self):
        self.guard = load_guard()
        self.dir = tempfile.mkdtemp()
        # مجلد ميجريشنز حقيقي مصغّر: القديم زي ما هو، والحالي، والـREADME
        shutil.copy(os.path.join(MIGRATIONS, OLD), self.dir)
        shutil.copy(os.path.join(MIGRATIONS, CURRENT), self.dir)
        with open(os.path.join(MIGRATIONS, README), encoding='utf-8') as fh:
            self.readme = fh.read()
        self.write_readme(CURRENT)

    def tearDown(self):
        shutil.rmtree(self.dir)

    def write_readme(self, names):
        text = self.readme
        for name in (CURRENT, NEXT):
            text = text.replace('`%s`' % name, '`%s`' % names)
        with open(os.path.join(self.dir, README), 'w', encoding='utf-8') as fh:
            fh.write(text)

    def add_next(self):
        with open(os.path.join(self.dir, NEXT), 'w', encoding='utf-8') as fh:
            fh.write(NEXT_BODY)

    # ── الحالة اللي المفروض تعدّي: الاسم المتوقع والـREADME اتحدّثوا مع الميجريشن ──
    def testANewerMigrationPassesWhenTheExpectedNameMovesWithIt(self):
        self.add_next()
        self.write_readme(NEXT)
        findings = self.guard.check(where=self.dir, old=OLD, new=NEXT, readme=README)
        self.assertEqual(findings, [], 'المصدر اتنقل والاسم اتنقل معاه — المفروض يعدّي')

    # ── الحالة اللي المفروض تقع: نفس الميجريشن من غير تحديث الاسم المتوقع ──
    def testTheSameMigrationFailsWhenTheExpectedNameDoesNotMove(self):
        self.add_next()
        findings = self.guard.check(where=self.dir, old=OLD, new=CURRENT, readme=README)
        self.assertTrue(findings, 'ميجريشن أحدث من غير تحديث الاسم المتوقع لازم يقع')
        self.assertTrue(any(NEXT in line and 'redefines hand_over' in line for line in findings),
                        findings)

    # ── والحالة اللي قبلها: الاسم اتحدّث لوحده من غير الميجريشن ──
    def testMovingTheExpectedNameWithoutTheFileFails(self):
        self.write_readme(NEXT)
        findings = self.guard.check(where=self.dir, old=OLD, new=NEXT, readme=README)
        self.assertTrue(any(NEXT in line and 'missing' in line for line in findings), findings)


class DollarQuote(unittest.TestCase):
    """ميجريشن ٢٨٩ج: `AS $$` جوه تعليق `--` قفل جسم الـDO في نص التعليق، والملف وقع على
    `42601`. الحارس بيلقط الحالة دي قبل التطبيق — مش بعد ما وكيل التجريبي يشغّلها."""

    def setUp(self):
        self.guard = load_guard()

    def testATagInsideALineCommentIsCaught(self):
        text = "do $$ begin\n  -- the tag is `AS $$` here\n  null;\nend $$;\n"
        why = self.guard.unbalanced_dollar_quote(text)
        self.assertIsNotNone(why, 'الوسم جوه التعليق لازم يتلقط')
        self.assertIn('line 2', why)

    def testATagInsideABlockCommentIsCaught(self):
        text = "do $$ begin\n  /* AS $$ */\n  null;\nend $$;\n"
        self.assertIsNotNone(self.guard.unbalanced_dollar_quote(text))

    def testACleanFileWithACustomTagPasses(self):
        text = "do $mig$ begin\n  -- AS $$ is fine here\n  null;\nend $mig$;\n"
        self.assertIsNone(self.guard.unbalanced_dollar_quote(text))

    def testAnUnclosedBlockIsCaught(self):
        self.assertIsNotNone(self.guard.unbalanced_dollar_quote("do $mig$ begin\n  null;\n"))

    def testTheRealMigrationFolderIsClean(self):
        findings = self.guard.check()
        self.assertEqual(findings, [], findings)


if __name__ == '__main__':
    unittest.main(verbosity=2)
