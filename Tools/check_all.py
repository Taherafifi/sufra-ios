#!/usr/bin/env python3
"""Runs every checker, and fails only on findings that are new.

The checkers are heuristics and the branch they run on already carries findings from before the
check joined the build. A gate that fails on all of them is a gate everybody learns to ignore; a
gate that fails only on new ones is a gate that holds.

    python3 Tools/check_all.py                  the gate
    python3 Tools/check_all.py --write-baseline rewrite the baselines from what is there now

A baseline is one finding per line in Tools/baselines/<checker>.txt. The line number is dropped
before comparing, so an edit above a known finding does not turn it into a new one. Baselines only
ever shrink: a finding that is fixed is removed from the file, and nothing is ever added by hand.

A checker that is missing fails the gate by its name (it used to be skipped), and a checker that
dies — non-zero exit with no findings of its own, or a traceback — fails it too. A checker that
exits non-zero only because it still reports findings already in its baseline does not: that is the
whole point of the baseline.

Behaviour tests live in Tools/tests and run before the checkers. They are not findings: no baseline
can swallow one, so a failing test fails the build, and a test file that is gone fails it too.
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BASELINES = os.path.join(HERE, 'baselines')

CHECKERS = ['row_check', 'model_check', 'member_check', 'view_check', 'binding_check',
            'call_check', 'init_check', 'foreach_check', 'scope_check', 'shadow_check',
            'error_check', 'migrations_check']

# امتحانات سلوك: بتتأكد إن الحارس نفسه بيقع في الحالة اللي المفروض يقع فيها.
# دي مش findings ومابتتدفنش في baseline — لو وقعت، البوابة تقع.
TESTS = ['tests/test_migrations_check.py', 'tests/test_check_all.py']

LINE_NO = re.compile(r':\d+:')


def key(line):
    return LINE_NO.sub(':', line.strip())


def read_baseline(name):
    path = os.path.join(BASELINES, name + '.txt')
    known = set()
    if os.path.exists(path):
        with open(path, encoding='utf-8') as fh:
            for line in fh:
                line = line.rstrip('\n')
                if line.strip() and not line.startswith('#'):
                    known.add(line.strip())
    return known


def write_baseline(name, findings):
    if not os.path.isdir(BASELINES):
        os.makedirs(BASELINES)
    path = os.path.join(BASELINES, name + '.txt')
    with open(path, 'w', encoding='utf-8') as fh:
        fh.write('# %s baseline: findings that were already there when the check joined the build.\n' % name)
        fh.write('# A new finding fails the build. Fixing one only removes its line.\n')
        for line in sorted(set(findings)):
            fh.write(line + '\n')


def findings_of(name, out):
    """The finding lines a checker printed, without its own summary lines."""
    lines = []
    for line in out.split('\n'):
        line = line.strip()
        if not line:
            continue
        if line.startswith(name + ':') or line.startswith('---'):
            continue
        lines.append(key(line))
    return lines


def run_tests(failed):
    """امتحانات السلوك: exit code، مش سطور findings. ملف ناقص أو امتحان واقع = البوابة تقع."""
    for rel in TESTS:
        path = os.path.join(HERE, rel)
        if not os.path.exists(path):
            print('--- %s: missing — the guard has no behaviour test' % rel)
            failed.append(rel)
            continue
        proc = subprocess.run([sys.executable, path], capture_output=True, text=True)
        out = (proc.stdout or '') + (proc.stderr or '')
        if proc.returncode != 0:
            print('--- %s: FAILED (behaviour test, no baseline)' % rel)
            print(out.strip())
            failed.append(rel)
        else:
            print('--- %s: ok' % rel)


def main():
    writing = '--write-baseline' in sys.argv
    new_total = 0
    failed = []

    run_tests(failed)

    for name in CHECKERS:
        path = os.path.join(HERE, name + '.py')
        if not os.path.exists(path):
            # الحارس نفسه بيفشل بالاسم: checker ناقص مش «صفر findings»، ده باب مفتوح
            print('--- %s: MISSING — the checker file is gone; the gate fails by its name' % name)
            failed.append(name)
            continue
        args = [sys.executable, path]
        if name == 'error_check':
            args += ['--write-baseline' if writing else '--baseline',
                     os.path.join(HERE, 'error_check_baseline.txt')]
        proc = subprocess.run(args, capture_output=True, text=True)
        out = (proc.stdout or '') + (proc.stderr or '')
        found = findings_of(name, proc.stdout or '')
        if writing and name != 'error_check' and proc.returncode == 0:
            write_baseline(name, found)
            print('--- %s: baseline written (%d)' % (name, len(set(found))))
            continue
        known = read_baseline(name)
        fresh = [f for f in found if f not in known]
        if name == 'error_check':
            # error_check owns its own baseline and its own exit code
            print('--- %s: %s' % (name, 'ok' if proc.returncode == 0 else 'NEW findings'))
            if proc.returncode != 0:
                print(out.strip())
                failed.append(name)
            continue
        # exit code الحارس: الحارس اللي **بيموت** لازم يوقف البناء باسمه، والحارس اللي بيرجع
        # غير صفر عشان عنده findings قديمة معروفة في الـbaseline مابيوقفش (وإلا البوابة تفشل على
        # طول، وده اللي بيعلّم الناس تتجاهلها). «بيموت» = رجع غير صفر ومفيش findings منه، أو
        # طبع traceback.
        crashed = proc.returncode != 0 and (not found or 'Traceback (most recent call last)' in out)
        if crashed:
            print('--- %s: FAILED (exit %d)' % (name, proc.returncode))
            print(out.strip()[:4000])
            failed.append(name)
        print('--- %s: %d finding(s), %d new' % (name, len(found), len(fresh)))
        for f in fresh:
            print('    NEW ' + f)
        new_total += len(fresh)

    if writing:
        return 0
    if new_total or failed:
        print('--- %d new finding(s), %d checker(s)/test(s) failed: the build fails on these'
              % (new_total, len(failed)))
        return 1
    print('--- no new findings')
    return 0


if __name__ == '__main__':
    sys.exit(main())

