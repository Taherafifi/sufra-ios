#!/usr/bin/env python3
"""امتحان سلوك لبوابة `check_all` — الحالتين اللي كانت البوابة بتعدّيهم.

قبل التعديل: checker ناقص كان `continue` (صفر findings = عدّى)، و`returncode != 0` كان بيتقرا
لـ`error_check` بس. يعني حارس وقع أو اتفك كان بيبان أخضر. الامتحان ده بيثبت إن الاتنين بقوا فشل
بالاسم، وإن الحارس السليم لسه بيعدّي.

    python3 Tools/tests/test_check_all.py
"""
import contextlib
import importlib.util
import io
import os
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)


def load_gate():
    spec = importlib.util.spec_from_file_location('check_all', os.path.join(TOOLS, 'check_all.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class Gate(unittest.TestCase):

    def setUp(self):
        self.gate = load_gate()
        self.dir = tempfile.mkdtemp()
        # الحارس بيتقرا من مجلد مؤقت، ومفيش امتحانات سلوك جواه: إحنا بنمتحن الحلقة نفسها
        self.gate.HERE = self.dir
        self.gate.BASELINES = os.path.join(self.dir, 'baselines')
        self.gate.TESTS = []
        self.argv = sys.argv
        sys.argv = ['check_all.py']

    def tearDown(self):
        sys.argv = self.argv
        import shutil
        shutil.rmtree(self.dir)

    def checker(self, name, body):
        with open(os.path.join(self.dir, name + '.py'), 'w', encoding='utf-8') as fh:
            fh.write(body)

    def run_gate(self):
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            rc = self.gate.main()
        return rc, buf.getvalue()

    def testACheckerFileThatIsGoneFailsTheGateByName(self):
        self.gate.CHECKERS = ['present', 'gone']
        self.checker('present', "print('')\n")
        rc, out = self.run_gate()
        self.assertEqual(rc, 1, out)
        self.assertIn('gone', out)
        self.assertIn('MISSING', out)

    def testACheckerThatExitsNonZeroFailsEvenWithNoNewFindings(self):
        self.gate.CHECKERS = ['boom']
        self.checker('boom', "import sys\nsys.exit(3)\n")
        rc, out = self.run_gate()
        self.assertEqual(rc, 1, out)
        self.assertIn('FAILED (exit 3)', out)

    def testACheckerWithOnlyBaselinedFindingsDoesNotFailTheGate(self):
        # row_check على الفرع بيرجع ١ لأن عنده ٥ findings قديمة في الـbaseline — البوابة مابتفشلش عليها
        self.gate.CHECKERS = ['known']
        self.checker('known', "print('Sufra/X.swift:1: something old')\nimport sys\nsys.exit(1)\n")
        os.makedirs(self.gate.BASELINES, exist_ok=True)
        with open(os.path.join(self.gate.BASELINES, 'known.txt'), 'w', encoding='utf-8') as fh:
            fh.write('Sufra/X.swift: something old\n')
        rc, out = self.run_gate()
        self.assertEqual(rc, 0, out)

    def testACleanCheckerStillPasses(self):
        self.gate.CHECKERS = ['fine']
        self.checker('fine', "print('')\n")
        rc, out = self.run_gate()
        self.assertEqual(rc, 0, out)
        self.assertIn('no new findings', out)


if __name__ == '__main__':
    unittest.main(verbosity=2)
