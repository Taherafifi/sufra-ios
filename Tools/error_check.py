#!/usr/bin/env python3
"""Where a blocked save puts its reason.

A save that refuses must say why where the person is looking: the top of the form, under the
toolbar, not at the bottom of a long form the eye never reaches. This tool reports, for every
screen that renders `model.error`, which child of its form/list the line is, so the ones sitting at
the bottom can be moved by one rule instead of by eye.

    python3 Tools/error_check.py           report
    python3 Tools/error_check.py --move    move the ones it can move, in place
"""
import io, os, re, sys

MARK = 'if let err = model.error {'
OPEN = re.compile(r'^(?P<ind>[ ]*)(?P<kind>Form|List|ScreenList\([^)]*\)|ScrollView)\s*\{\s*$')


def files(root='Sufra'):
    for name in sorted(os.listdir(root)):
        if name.endswith('.swift'):
            yield os.path.join(root, name)


def find_block(lines, i):
    """The end index of the `if let err = model.error {` block that starts at line i."""
    depth = 0
    for j in range(i, len(lines)):
        depth += lines[j].count('{') - lines[j].count('}')
        if depth <= 0:
            return j
    return None


def scan(path):
    lines = io.open(path, encoding='utf-8').read().split('\n')
    out = []
    for i, line in enumerate(lines):
        if MARK not in line:
            continue
        end = find_block(lines, i)
        if end is None:
            out.append((i, None, 'unclosed block'))
            continue
        ind = len(line) - len(line.lstrip())
        # the container this block sits in: the nearest opening above it with less indentation
        owner = None
        for k in range(i - 1, -1, -1):
            m = OPEN.match(lines[k])
            if m and len(m.group('ind')) < ind:
                owner = (k, m.group('kind'), len(m.group('ind')))
                break
        if owner is None:
            out.append((i, None, 'no form/list above it'))
            continue
        # how many sibling children come before it at the same indentation
        before = 0
        for k in range(owner[0] + 1, i):
            stripped = lines[k].strip()
            # a comment above the block is not a child of the form: counting the two lines that
            # explain why the block moved to the top reported the moved block as child #3, at the
            # bottom, and failed the build on the fix itself (exam #200)
            if not stripped or stripped.startswith('//'):
                continue
            if len(lines[k]) - len(lines[k].lstrip()) == ind:
                before += 1
        out.append((i, end, 'child #%d of %s' % (before + 1, owner[1])))
    return lines, out


def read_baseline(path):
    """The findings that were already there when the check was made part of the build.

    The count alone would be wrong: a fix in one screen and a new block in another leave the number
    the same. The key is the file and the note, so a block that was known stays known and a block
    that moved stays known, while a new one fails the build.
    """
    known = set()
    if not path or not os.path.exists(path):
        return known
    for line in io.open(path, encoding='utf-8').read().split('\n'):
        if not line.strip() or line.startswith('#'):
            continue
        parts = line.split('\t')
        if len(parts) == 2:
            known.add((parts[0].strip(), parts[1].strip()))
    return known


def main():
    move = '--move' in sys.argv
    baseline = None
    write_baseline = None
    for i, a in enumerate(sys.argv):
        if a == '--baseline' and i + 1 < len(sys.argv):
            baseline = sys.argv[i + 1]
        if a == '--write-baseline' and i + 1 < len(sys.argv):
            write_baseline = sys.argv[i + 1]
    known = read_baseline(baseline)
    seen = []
    fresh = []
    total = 0
    for path in files():
        lines, found = scan(path)
        if not found:
            continue
        for i, end, note in found:
            total += 1
            state = 'bottom' if note.startswith('child #') and not note.startswith('child #1 ') else 'top'
            print('%-34s line %4d  %-24s %s' % (path, i + 1, note, state))
            seen.append((path, note))
            # only a block at the bottom can be a new finding: a block that moved to the top has
            # a note the baseline never carried, and that is the fix, not a regression
            if baseline and state == 'bottom' and (path, note) not in known:
                fresh.append((path, i + 1, note))
            if move and state == 'bottom':
                block = lines[i:end + 1]
                rest = lines[:i] + lines[end + 1:]
                # the first child of the same form/list, found again in the trimmed file
                sub = io.open(path, encoding='utf-8').read().split('\n')
                head = i
                anchor = None
                ind = len(lines[i]) - len(lines[i].lstrip())
                for k in range(head - 1, -1, -1):
                    m = OPEN.match(sub[k])
                    if m and len(m.group('ind')) < ind:
                        anchor = k + 1
                        break
                if anchor is None:
                    continue
                new = rest[:anchor] + block + rest[anchor:]
                io.open(path, 'w', encoding='utf-8').write('\n'.join(new))
                print('   moved to the top of its form')
                break
    print('--- %d error block(s)' % total)
    if write_baseline:
        rows = ['# error_check baseline — the blocks that were already at the bottom when this check',
                '# joined the build. A new one fails the build; fixing one only shrinks this list.',
                '']
        for path, note in sorted(set(seen)):
            rows.append(path + '\t' + note)
        io.open(write_baseline, 'w', encoding='utf-8').write('\n'.join(rows) + '\n')
        print('--- baseline written to %s (%d)' % (write_baseline, len(set(seen))))
        return 0
    if baseline:
        if fresh:
            print('--- %d NEW block(s) at the bottom, not in the baseline:' % len(fresh))
            for path, line, note in fresh:
                print('    %s:%d  %s' % (path, line, note))
            return 1
        print('--- no new blocks')
    return 0


if __name__ == '__main__':
    sys.exit(main())
