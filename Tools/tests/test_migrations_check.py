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


class ScenarioRule(unittest.TestCase):
    """كل ميجريشن جديد لازم يكون له صف في الـREADME وسيناريو مسجّل في `SCENARIOS`.

    القاعدة من `2026-12-31` ورايح؛ الميجريشنات الأقدم اتكتبت قبلها ومش داخلة.
    """

    MIG = '2026-12-31_300_example.sql'
    FIX = '2026-12-31_example_scenarios.sql'

    def setUp(self):
        self.guard = load_guard()
        self.dir = tempfile.mkdtemp()
        self.mig = os.path.join(self.dir, 'migrations')
        self.fix = os.path.join(self.dir, 'fixtures')
        os.makedirs(self.mig)
        os.makedirs(self.fix)
        self.write(self.mig, 'README.md', '# ميجريشنز\n\n')
        self.write(self.mig, self.MIG, '-- ميجريشن جديد\nselect 1;\n')
        self.guard.SCENARIOS = {}

    def tearDown(self):
        shutil.rmtree(self.dir)

    def write(self, where, name, text):
        with open(os.path.join(where, name), 'w', encoding='utf-8') as fh:
            fh.write(text)

    def testANewMigrationWithoutAReadmeRowFails(self):
        findings = self.guard.check_new_migrations(self.mig)
        self.assertTrue(any(self.MIG in f and 'not named in' in f for f in findings), findings)

    def testANewMigrationWithoutAScenarioFails(self):
        self.write(self.mig, 'README.md', '`%s`\n' % self.MIG)
        findings = self.guard.check_new_migrations(self.mig)
        self.assertTrue(any(self.MIG in f and 'no scenario registered' in f for f in findings),
                        findings)

    def testAScenarioRegisteredButMissingFromFixturesFails(self):
        self.write(self.mig, 'README.md', '`%s`\n' % self.MIG)
        self.guard.SCENARIOS = {self.MIG: self.FIX}
        findings = self.guard.check_new_migrations(self.mig)
        self.assertTrue(any(self.FIX in f and 'not in supabase/fixtures' in f for f in findings),
                        findings)

    def testANamedMigrationWithItsScenarioPasses(self):
        self.write(self.mig, 'README.md', '`%s`\n' % self.MIG)
        self.guard.SCENARIOS = {self.MIG: self.FIX}
        self.write(self.fix, self.FIX, 'begin; rollback;\n')
        self.assertEqual(self.guard.check_new_migrations(self.mig), [])

    def testAnOlderMigrationIsNotSubjectToTheRule(self):
        os.remove(os.path.join(self.mig, self.MIG))
        self.write(self.mig, '2026-12-19_old_thing.sql', 'select 1;\n')
        self.assertEqual(self.guard.check_new_migrations(self.mig), [])


class FixtureRule(unittest.TestCase):
    """ملف سيناريو جديد ومحدش بيشاور عليه = سيناريو مدفون."""

    FIX = '2026-12-31_orphan_scenarios.sql'

    def setUp(self):
        self.guard = load_guard()
        self.dir = tempfile.mkdtemp()
        self.mig = os.path.join(self.dir, 'migrations')
        self.fix = os.path.join(self.dir, 'fixtures')
        os.makedirs(self.mig)
        os.makedirs(self.fix)
        with open(os.path.join(self.mig, 'README.md'), 'w', encoding='utf-8') as fh:
            fh.write('# ميجريشنز\n')
        self.guard.SCENARIOS = {}

    def tearDown(self):
        shutil.rmtree(self.dir)

    def testAnUnusedFixtureFails(self):
        with open(os.path.join(self.fix, self.FIX), 'w', encoding='utf-8') as fh:
            fh.write('begin; rollback;\n')
        findings = self.guard.check_fixtures(self.mig)
        self.assertTrue(any(self.FIX in f for f in findings), findings)

    def testAFixtureUsedByAMigrationPasses(self):
        with open(os.path.join(self.fix, self.FIX), 'w', encoding='utf-8') as fh:
            fh.write('begin; rollback;\n')
        self.guard.SCENARIOS = {'2026-12-31_300_x.sql': self.FIX}
        self.assertEqual(self.guard.check_fixtures(self.mig), [])

    def testAFixtureNamedInTheReadmePasses(self):
        with open(os.path.join(self.fix, self.FIX), 'w', encoding='utf-8') as fh:
            fh.write('begin; rollback;\n')
        with open(os.path.join(self.mig, 'README.md'), 'a', encoding='utf-8') as fh:
            fh.write('`%s`\n' % self.FIX)
        self.assertEqual(self.guard.check_fixtures(self.mig), [])

    def testAnOlderFixtureIsNotSubjectToTheRule(self):
        with open(os.path.join(self.fix, '2026-12-19_old_fixture.sql'), 'w', encoding='utf-8') as fh:
            fh.write('begin; rollback;\n')
        self.assertEqual(self.guard.check_fixtures(self.mig), [])


if __name__ == '__main__':
    unittest.main(verbosity=2)

