#!/usr/bin/env python3
"""A mirror of StatementPaper, rendered to PNG so the sheet can be looked at without a Mac.

The Swift side is the deliverable; this repeats its arithmetic (page size, margins, type sizes,
row heights, packing rules) with the same numbers and draws the same blocks, so the layout can be
inspected here. It is a mirror, not the app's output: the first real page comes from the build.
"""
import io
import json
import sys
import datetime
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, 'Tools')
import demo_card as E

SCALE = 2
FONT_R = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
FONT_B = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'

PAGE = (595.2, 841.9)
MARGIN = 18.0
CONTENT_W = PAGE[0] - MARGIN * 2
CONTENT_BOTTOM = PAGE[1] - MARGIN

H1, H2, BASE, TABLE, SMALL = 13.5, 10.5, 9.75, 8.6, 8.25
PAD_V, PAD_H, BORDER, LH = 3.0, 4.5, 0.75, 1.5
BAND, STRIP_FILL = (238, 238, 238), (246, 246, 246)
RULE, STRIP_RULE = (185, 185, 185), (138, 138, 138)
OWED, CREDIT, GREY = (168, 56, 42), (43, 107, 63), (115, 115, 115)


def money(x):
    v = round(x * 100) / 100
    return "{:,}".format(int(v)) if v == int(v) else "{:,}".format(v)


def font(size, bold):
    return ImageFont.truetype(FONT_B if bold else FONT_R, int(round(size * SCALE)))


def wrap(text, size, bold, width):
    """The lines a run takes in a cell of this width, by words."""
    f = font(size, bold)
    words = str(text).split()
    if not words:
        return ['']
    lines, current = [], ''
    for w in words:
        trial = (current + ' ' + w).strip()
        if f.getlength(trial) <= width * SCALE or not current:
            current = trial
        else:
            lines.append(current)
            current = w
    lines.append(current)
    return lines


class Run:
    def __init__(self, text, size=TABLE, bold=False, grey=False, color=None):
        self.text, self.size, self.bold, self.grey, self.color = text, size, bold, grey, color


class Cell:
    def __init__(self, runs, span=1, bold=False):
        self.runs = runs if isinstance(runs, list) else [Run(runs, bold=bold)]
        self.span = span


class Row:
    def __init__(self, cells, total=False):
        self.cells, self.total = cells, total


class Table:
    def __init__(self, fractions, header, rows):
        self.fractions, self.header, self.rows = fractions, header, rows


def columns(table):
    total = sum(table.fractions)
    return [CONTENT_W * f / total for f in table.fractions]


def run_height(run, width):
    return len(wrap(run.text, run.size, run.bold, width)) * run.size * LH


def text_height(runs, width):
    return sum(run_height(r, width) for r in runs)


def cell_height(cell, width):
    return text_height(cell.runs, width - PAD_H * 2) + PAD_V * 2


def row_height(row, table):
    widths = columns(table)
    height, index = 0.0, 0
    for cell in row.cells:
        span = 0
        while span < max(1, cell.span) and index + span < len(widths):
            span += 1
        width = sum(widths[index:min(len(widths), index + span)])
        height = max(height, cell_height(cell, width))
        index += max(1, span)
    return height


def piece_height(piece):
    kind = piece[0]
    if kind == 'h1':
        return H1 * LH + 10
    if kind == 'strip':
        return BASE * LH + PAD_V * 2 + 8
    if kind == 'note':
        return BASE * LH + 5
    if kind == 'h2':
        return H2 * LH + 10
    if kind == 'header':
        return row_height(Row(piece[1]), piece[2])
    if kind == 'row':
        return row_height(piece[1], piece[2])
    return BASE * LH + 10


def flatten(blocks):
    out = []
    for block in blocks:
        kind = block[0]
        if kind == 'table':
            table = block[1]
            if table.header:
                out.append(('header', table.header, table))
            for row in table.rows:
                out.append(('row', row, table))
        else:
            out.append(block)
    return out


def paginate(blocks):
    pieces = flatten(blocks)
    pages, current, used, last_header = [], [], 0.0, None
    limit = CONTENT_BOTTOM - MARGIN
    for index, piece in enumerate(pieces):
        if piece[0] == 'header':
            last_header = piece
        needed = piece_height(piece)
        if index + 1 < len(pieces) and piece[0] in ('h2', 'header'):
            needed += piece_height(pieces[index + 1])
        if used + needed > limit and current:
            pages.append(current)
            current, used = [], 0.0
            if piece[0] == 'row' and last_header:
                current.append(last_header)
                used += piece_height(last_header)
        current.append(piece)
        used += piece_height(piece)
    if current:
        pages.append(current)
    return pages or [[]]


def draw_page(page, number, total_pages):
    img = Image.new('RGB', (int(PAGE[0] * SCALE), int(PAGE[1] * SCALE)), 'white')
    d = ImageDraw.Draw(img)

    def put(runs, rect, align='right'):
        x, y, w, h = [v * SCALE for v in rect]
        for run in runs:
            lines = wrap(run.text, run.size, run.bold, rect[2])
            f = font(run.size, run.bold)
            color = run.color or (GREY if run.grey else (0, 0, 0))
            for line in lines:
                base = y + run.size * SCALE * LH * 0.78
                if align == 'right':
                    d.text((x + w, base), line, font=f, fill=color, anchor='rs',
                           direction='rtl', language='ar')
                else:
                    d.text((x, base), line, font=f, fill=color, anchor='ls',
                           direction='rtl', language='ar')
                y += run.size * SCALE * LH

    def line(x1, y1, x2, y2, weight=BORDER, color=RULE):
        d.line([(x1 * SCALE, y1 * SCALE), (x2 * SCALE, y2 * SCALE)],
               fill=color, width=max(1, int(round(weight * SCALE))))

    def fill(rect, color):
        d.rectangle([rect[0] * SCALE, rect[1] * SCALE, (rect[0] + rect[2]) * SCALE,
                     (rect[1] + rect[3]) * SCALE], fill=color)

    def draw_row(row, table, y, band, top_edge=False):
        widths = columns(table)
        height = row_height(row, table)
        if band:
            fill((MARGIN, y, CONTENT_W, height), BAND)
        if top_edge:
            line(MARGIN, y, MARGIN + CONTENT_W, y)
        x, index = MARGIN + CONTENT_W, 0
        for cell in row.cells:
            span = 0
            while span < max(1, cell.span) and index + span < len(widths):
                span += 1
            width = sum(widths[index:min(len(widths), index + span)])
            line(x, y, x, y + height)
            line(x - width, y, x - width, y + height)
            put(cell.runs, (x - width + PAD_H, y + PAD_V, width - PAD_H * 2, height - PAD_V * 2))
            x -= width
            index += max(1, span)
        line(MARGIN, y + height, MARGIN + CONTENT_W, y + height)

    y = MARGIN
    for piece in page:
        kind = piece[0]
        if kind == 'h1':
            put([Run(piece[1], size=H1, bold=True)], (MARGIN, y, CONTENT_W, piece_height(piece)))
        elif kind == 'strip':
            box = (MARGIN, y, CONTENT_W, piece_height(piece) - 8)
            fill(box, STRIP_FILL)
            d.rectangle([box[0] * SCALE, box[1] * SCALE, (box[0] + box[2]) * SCALE,
                         (box[1] + box[3]) * SCALE], outline=STRIP_RULE, width=1)
            inner = (box[0] + PAD_H, box[1] + PAD_V, box[2] - PAD_H * 2, box[3] - PAD_V * 2)
            half = inner[2] / 2
            put([Run(piece[1], size=BASE)], (inner[0] + half, inner[1], half, inner[3]))
            put([Run(piece[2], size=BASE)], (inner[0], inner[1], half, inner[3]), align='left')
        elif kind == 'note':
            put([Run(piece[1], size=BASE, color=CREDIT if piece[2] else None)],
                (MARGIN, y, CONTENT_W, piece_height(piece)))
        elif kind == 'h2':
            put([Run(piece[1], size=H2, bold=True)], (MARGIN, y + 6, CONTENT_W, piece_height(piece)))
        elif kind == 'header':
            draw_row(Row(piece[1]), piece[2], y, True, top_edge=True)
        elif kind == 'row':
            draw_row(piece[1], piece[2], y, piece[1].total)
        else:
            put([Run(piece[1], size=BASE)], (MARGIN, y + 6, CONTENT_W, piece_height(piece)))
        y += piece_height(piece)
    return img


# ---------------------------------------------------------------- the document

def stamp():
    return '17/12/2026 08:17 ص'


def day(value):
    p = str(value).split('-')
    return "%s/%s/%s" % (p[2], p[1], p[0]) if len(p) == 3 else value


def clock(millis):
    if millis is None:
        return ''
    d = datetime.datetime.fromtimestamp(millis / 1000)
    return d.strftime('%I:%M ') + ('ص' if d.hour < 12 else 'م')


def blocks(doc, row, officer, name):
    out = [('h1', 'كشف حساب الميس، ' + name)]
    out.append(('strip', 'تاريخ ووقت الإصدار: ' + stamp(), 'أصدره: طاهر (مسؤول الميس)'))

    his = sorted([m for m in doc['meals'] if row['id'] in m.get('eaters', [])], key=lambda m: m['date'])
    out.append(('h2', 'الوجبات اللي أكلها (%d)' % len(his)))
    rows = []
    for m in his:
        heads, _per = E.meal_split(m)
        share = 0 if m.get('sub') else heads[m['eaters'].index(row['id'])]
        g = m.get('g') or {}
        hosted = g.get('n', 0) if (g.get('mode') == 'o' and g.get('host') == row['id']) else 0
        mine = share * (1 + hosted)
        ing = []
        for i in m.get('ings', []):
            q = i.get('q') if i.get('q') is not None else i.get('use', 0)
            pieces = ' قطعة' if i.get('b') == 'c' else ''
            if i.get('s') == 'i':
                ing.append(Run('%s %s%s (صرف)' % (i['n'], money(q), pieces), size=SMALL))
            else:
                ing.append(Run('%s %s%s × %s = %s' % (i['n'], money(q), pieces,
                                                     money(i.get('p', 0)), money(q * i.get('p', 0))),
                               size=SMALL))
        if not ing:
            ing = [Run('-')]
        eaters = [Run(str(len(m.get('eaters', []))))]
        if g.get('n'):
            eaters.append(Run('ضيوف: %s' % money(E.guest_cost(m)), size=SMALL, grey=True))
        kind = 'مدعومة، موزعة على الكل' if m.get('sub') else ('مشتريات' if m.get('ings') else '')
        second = ('غداء · ' + kind) if kind else 'غداء'
        date_runs = [Run(day(m['date']))]
        if clock(m.get('at')):
            date_runs.append(Run(clock(m.get('at')), size=SMALL, grey=True))
        rows.append(Row([
            Cell(date_runs),
            Cell([Run(m['name'], bold=True), Run(second, size=SMALL, grey=True)]),
            Cell(ing),
            Cell(money(m.get('total', 0))),
            Cell(eaters),
            Cell([Run(money(mine), bold=True)]),
        ]))
    rows.append(Row([Cell('إجمالي أكله', span=5), Cell(money(row['own']))], total=True))
    out.append(('table', Table([0.13, 0.16, 0.26, 0.14, 0.15, 0.16],
                               [Cell('التاريخ'), Cell('الأكلة'), Cell('المكونات وأسعارها'),
                                Cell('إجمالي الوجبة'), Cell('عدد الآكلين'), Cell('نصيبه')], rows)))

    out.append(('h2', 'النثريات (غاز، توابل، صابون...)'))
    inc_rows = []
    inv = E.misc_inventory(doc)
    named = {}
    for key, item in doc.get('mst', {}).items():
        named[key] = (item.get('item', ''), item.get('unit', ''))
    for b in doc.get('buys', []):
        if b.get('k') == 'm':
            named.setdefault('b|' + b.get('item', ''), (b.get('item', ''), b.get('unit', '')))
    for key, item in inv.items():
        used = item.get('available', 0) - item.get('remaining', 0)
        if item.get('usedValue', 0) <= 0.001:
            continue
        name, unit = named.get(key, ('', ''))
        inc_rows.append(Row([Cell(name), Cell('%s %s' % (money(used), unit)),
                             Cell(money(item['usedValue']))]))
    waste = E.waste_distributed(doc)
    if waste > 0.005:
        inc_rows.append(Row([Cell('هالك/تالف موزّع', span=2), Cell(money(waste))]))
    misc_used = E.misc_used(doc)
    total = misc_used + waste
    inc_rows.append(Row([Cell('نثريات الشهر %s: %s بالتساوي على الضباط + %s على الوجبات'
                              % (money(total), money(misc_used), money(waste)), span=2),
                         Cell(money(total))], total=True))
    gas_mine, gas_meals = 0.0, 0
    for m in his:
        cents = sum(s.get('cents', 0) for s in m.get('gasShares', []) if s.get('id') == row['id'])
        if cents / 100 > 0.005:
            gas_mine += cents / 100
            gas_meals += 1
    if gas_mine > 0.004:
        inc_rows.append(Row([Cell('غاز الأنبوبة'), Cell('%d وجبة' % gas_meals), Cell(money(gas_mine))]))
    label = ('نصيبه من النثريات + غاز ' + money(gas_mine)) if gas_mine > 0.004 else 'نصيبه من النثريات'
    inc_rows.append(Row([Cell(label, span=2), Cell(money(row['nc']))], total=True))
    out.append(('table', Table([0.46, 0.30, 0.24],
                               [Cell('الصنف'), Cell('المستهلك'), Cell('القيمة')], inc_rows)))

    out.append(('h2', 'الحساب'))
    acc = [Row([Cell('أكله'), Cell(money(row['own']))]),
           Row([Cell('نثرياته'), Cell(money(row['nc']))])]
    subsidised = row['share'] - row['nc']
    if abs(subsidised) > 0.005:
        acc.append(Row([Cell('أكل مدعوم موزع'), Cell(money(subsidised))]))
    acc.append(Row([Cell('مرحّل من قبل'), Cell(money(row['opening']))]))
    acc.append(Row([Cell('الإجمالي', bold=True), Cell(money(row['total']), bold=True)], total=True))
    acc.append(Row([Cell('المدفوع'), Cell(money(row['paid']))]))
    standing = row['standing']
    if standing > 0.005:
        last = Cell([Run('عليه ' + money(standing), bold=True, color=OWED)])
    elif standing < -0.005:
        last = Cell([Run('له ' + money(-standing), bold=True, color=CREDIT)])
    else:
        last = Cell([Run('خالص', bold=True)])
    acc.append(Row([Cell('المتبقي', bold=True), last], total=True))
    out.append(('table', Table([0.5, 0.5], None, acc)))

    pays = [p for p in doc.get('pays', []) if p.get('o') == row['id']]
    if pays:
        out.append(('h2', 'الدفعات'))
        out.append(('table', Table([0.6, 0.4], [Cell('التاريخ'), Cell('المبلغ')],
                                   [Row([Cell([Run(day(p['d']))] + ([Run(clock(p.get('at')), size=SMALL, grey=True)] if clock(p.get('at')) else [])),
                                         Cell(money(p.get('a', 0)))]) for p in pays])))
    out.append(('closing', 'أساسي الميس المدفوع: %s جنيه (خارج الحساب الشهري).' % money(row['feePaid'])))
    return out


def main(argv):
    path = argv[1] if len(argv) > 1 else '/downloads/sufra-demo-12-2026.json'
    oid = argv[2] if len(argv) > 2 else 'o1'
    out = argv[3] if len(argv) > 3 else '/tmp/paper'
    doc = json.load(io.open(path, encoding='utf-8'))
    rows, _, _, _ = E.accounts(doc)
    row = next(r for r in rows if r['id'] == oid)
    officer = next(o for o in doc['officers'] if o['id'] == oid)
    b = blocks(doc, row, officer, row['name'])
    pages = paginate(b)
    print("pages %d, heights %s, limit %.1f" % (len(pages), [round(sum(piece_height(p) for p in page), 1) for page in pages], CONTENT_BOTTOM - MARGIN))
    for i, page in enumerate(pages, 1):
        img = draw_page(page, i, len(pages))
        target = "%s-p%d.png" % (out, i)
        img.save(target)
        print("wrote", target)


if __name__ == '__main__':
    main(sys.argv)
