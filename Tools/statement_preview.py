#!/usr/bin/env python3
"""A preview of the statement sheet, drawn with the same numbers StatementEngine draws with.

There is no Swift toolchain on this box, so the PDF itself cannot be produced here. This mirrors
the layout arithmetic — the page size, the bands, the row heights, the two tables, the packing into
pages — and renders the pages to PNG with a shaped Arabic font, so the thing can be looked at
instead of imagined. It is a mirror, not the app's own output: the first real page comes from the
build. What it does prove is the geometry: columns, rules, totals, the footer, and whether a row
lands where the arithmetic says it does.

    python3 Tools/statement_preview.py /downloads/sufra-demo-12-2026.json o1 /tmp/statement
"""
import json
import sys
import io
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, 'Tools')
import demo_card as E

# ---- the same paper StatementEngine declares
PAGE = (595, 842)
MARGIN = 44
TOP = 44
BOTTOM_BAND = 84
HEADER_H = 100
SECTION_H = 26
TABLE_HEADER_H = 22
ROW_H = 18
GAP_H = 14
CONTENT_W = PAGE[0] - MARGIN * 2
CONTENT_H = PAGE[1] - BOTTOM_BAND - TOP

SCALE = 2
FONT_R = '/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf'
FONT_B = '/usr/share/fonts/truetype/noto/NotoSansArabic-Bold.ttf'
DAYS = ["الأحد", "الاتنين", "التلات", "الأربع", "الخميس", "الجمعة", "السبت"]


def weekday(day):
    import datetime
    try:
        d = datetime.date.fromisoformat(day)
    except ValueError:
        return ""
    return DAYS[(d.isoweekday() % 7)]


def money(x):
    v = round(x * 100) / 100
    if v == int(v):
        return "{:,}".format(int(v))
    return "{:,}".format(v)


def sheet(row, meals, name, phone, battalion, period_from, today):
    label_w = round(CONTENT_W * 0.62, 2)
    fig_w = CONTENT_W - label_w
    date_w, day_w, share_w = 84, 64, 80
    meal_w = CONTENT_W - date_w - day_w - share_w
    pieces = [("header", HEADER_H)]
    pieces.append(("thead", TABLE_HEADER_H,
                   [("البيان", label_w, "right", False),
                    ("المبلغ بالجنيه", fig_w, "left", True)]))
    lines = [
        ("أكله", row['own'], False),
        ("نثرياته", row['nc'] - row['gas'], False),
        ("غازُه", row['gas'], False),
        ("نصيب المدعوم", row['share'] - row['nc'], False),
        ("رصيد مرحّل ومبالغ افتتاحية", row['opening'], False),
        ("الإجمالي", row['total'], True),
        ("المدفوع", row['paid'], True),
        ("أساسي الميس اللي دفعه", row['feePaid'], True),
        ("اللي أخده وقت التصفية", 0.0, True),
        ("المتبقي عليه" if row['standing'] >= 0 else "المتبقي له", abs(row['standing']), True),
    ]
    for label, value, total in lines:
        pieces.append(("row", ROW_H, [(label, label_w, "right", total),
                                      (money(value), fig_w, "left", total)], total))
    if meals:
        total = sum(m[1] for m in meals)
        pieces.append(("gap", GAP_H))
        pieces.append(("section", SECTION_H, "وجباته"))
        pieces.append(("thead", TABLE_HEADER_H,
                       [("التاريخ", date_w, "right", False),
                        ("اليوم", day_w, "right", False),
                        ("الوجبة", meal_w, "right", False),
                        ("نصيبه", share_w, "left", False)]))
        for date, amount, mname in meals:
            pieces.append(("row", ROW_H, [(date, date_w, "right", False),
                                          (weekday(date), day_w, "right", False),
                                          (mname, meal_w, "right", False),
                                          (money(amount), share_w, "left", False)], False))
        pieces.append(("row", ROW_H, [("الإجمالي", date_w + day_w + meal_w, "right", True),
                                      (money(total), share_w, "left", True)], True))
    return pieces


def paginate(pieces):
    pages, current, used, columns = [], [], 0, None
    for index, piece in enumerate(pieces):
        if piece[0] == "thead":
            columns = piece[2]
        needed = piece[1]
        if index + 1 < len(pieces) and piece[0] in ("section", "thead"):
            needed += pieces[index + 1][1]
        if used + needed > CONTENT_H and current:
            pages.append(current)
            current, used = [], 0
            if piece[0] == "row" and columns:
                current.append(("thead", TABLE_HEADER_H, columns))
                used += TABLE_HEADER_H
        current.append(piece)
        used += piece[1]
    if current:
        pages.append(current)
    return pages or [[]]


def draw_page(page, number, total_pages, name, battalion, today, period_from, phone):
    W, H = PAGE[0] * SCALE, PAGE[1] * SCALE
    img = Image.new("RGB", (W, H), "white")
    d = ImageDraw.Draw(img)

    def font(size, bold):
        return ImageFont.truetype(FONT_B if bold else FONT_R, int(round(size * SCALE)))

    def put(text, rect, size, bold=False, align="right", grey=False):
        x, y, w, h = [v * SCALE for v in rect]
        f = font(size, bold)
        fill = (90, 90, 90) if grey else (0, 0, 0)
        base = y + size * SCALE * 1.02
        if align == "right":
            d.text((x + w, base), text, font=f, fill=fill, anchor="rs",
                   direction="rtl", language="ar")
        elif align == "left":
            d.text((x, base), text, font=f, fill=fill, anchor="ls",
                   direction="rtl", language="ar")
        else:
            d.text((x + w / 2, base), text, font=f, fill=fill, anchor="ms",
                   direction="rtl", language="ar")

    def rule(y, x1=MARGIN, x2=MARGIN + CONTENT_W, weight=0.6):
        yy = y * SCALE
        d.line([(x1 * SCALE, yy), (x2 * SCALE, yy)], fill=(0, 0, 0),
               width=max(1, int(round(weight * SCALE))))

    def band(y, h, shade):
        d.rectangle([MARGIN * SCALE, y * SCALE, (MARGIN + CONTENT_W) * SCALE,
                     (y + h) * SCALE], fill=(int(shade * 255),) * 3)

    if number > 1:
        put("كشف حساب " + name + " - تابع", (MARGIN, 18, CONTENT_W, 14), 9, grey=True)
        rule(36)

    y = TOP
    for piece in page:
        kind = piece[0]
        if kind == "header":
            put(battalion, (MARGIN, y, CONTENT_W, 20), 15, bold=True)
            put("كشف حساب", (MARGIN, y + 20, CONTENT_W, 30), 22, bold=True)
            who = name if not phone else name + " - " + phone
            put("الضابط: " + who, (MARGIN, y + 54, CONTENT_W, 16), 11.5)
            src = period_from or "أول الشهر"
            put("الفترة: من " + src + " إلى " + today, (MARGIN, y + 70, CONTENT_W, 16), 11)
            put("صدر في " + today, (MARGIN, y + 86, CONTENT_W, 12), 9, grey=True)
            rule(y + 97, weight=1.0)
        elif kind == "section":
            put(piece[2], (MARGIN, y + 4, CONTENT_W, 18), 12, bold=True)
            rule(y + 23)
        elif kind == "thead":
            band(y, TABLE_HEADER_H, 0.92)
            x = MARGIN + CONTENT_W
            for text, width, align, bold in piece[2]:
                x -= width
                if align == "left":
                    put(text, (x + 6, y + 4, width - 6, ROW_H - 2), 10, bold=True, align="left")
                else:
                    put(text, (x, y + 4, width - 6, ROW_H - 2), 10, bold=True, align="right")
            rule(y + TABLE_HEADER_H, weight=0.8)
        elif kind == "row":
            cells, total = piece[2], piece[3]
            if total:
                rule(y + 0.5, weight=1.1)
            x = MARGIN + CONTENT_W
            for text, width, align, bold in cells:
                x -= width
                if align == "left":
                    put(text, (x + 6, y + 4, width - 6, ROW_H - 2), 11, bold=bold, align="left")
                else:
                    put(text, (x, y + 4, width - 6, ROW_H - 2), 11, bold=bold, align="right")
            if not total:
                rule(y + ROW_H, weight=0.35)
        y += piece[1]

    top = PAGE[1] - BOTTOM_BAND
    rule(top, weight=0.8)
    put(battalion + " - كشف حساب " + name, (MARGIN, top + 4, CONTENT_W, 13), 8.5, grey=True)
    if number == total_pages:
        line_y = top + 38
        x = MARGIN + CONTENT_W - 150
        rule(line_y, x, x + 150)
        put("توقيع الضابط", (x, line_y + 2, 150, 12), 8.5, align="center", grey=True)
        rule(line_y, MARGIN, MARGIN + 150)
        put("توقيع مسؤول الميس", (MARGIN, line_y + 2, 150, 12), 8.5, align="center", grey=True)
    put("صفحة " + str(number) + " من " + str(total_pages),
        (MARGIN, PAGE[1] - 24, CONTENT_W, 13), 9, align="center", grey=True)
    return img


def main(argv):
    path = argv[1] if len(argv) > 1 else '/downloads/sufra-demo-12-2026.json'
    oid = argv[2] if len(argv) > 2 else 'o1'
    out = argv[3] if len(argv) > 3 else '/tmp/statement'
    doc = json.load(io.open(path, encoding='utf-8'))
    rows, _, _, _ = E.accounts(doc)
    row = next(r for r in rows if r['id'] == oid)
    officer = next(o for o in doc['officers'] if o['id'] == oid)
    meals = []
    for m in sorted([m for m in doc['meals'] if oid in m.get('eaters', [])], key=lambda m: m['date']):
        heads, _per = E.meal_split(m)
        share = 0 if m.get('sub') else heads[m['eaters'].index(oid)]
        meals.append((m['date'], share, m['name']))
        g = m.get('g') or {}
        if g.get('mode') == 'o' and g.get('host') == oid and not m.get('sub'):
            meals.append((m['date'], E.guest_cost(m), "ضيوف على حسابك (" + str(g.get('n', 0)) + ")"))
    pieces = sheet(row, meals, row['name'], officer.get('ph', ''), 'الكتيبة ١',
                   doc.get('perStart', ''), '2026-12-17')
    pages = paginate(pieces)
    print("row: own %.2f total %.2f paid %.2f fee %.2f standing %.2f"
          % (row['own'], row['total'], row['paid'], row['feePaid'], row['standing']))
    print("meal rows %d, column total %.2f, أكله %.2f, equal: %s"
          % (len(meals), sum(m[1] for m in meals), row['own'],
             abs(sum(m[1] for m in meals) - row['own']) < 0.01))
    print("content height %d; pages %d; used %s"
          % (CONTENT_H, len(pages), [sum(p[1] for p in page) for page in pages]))
    for i, page in enumerate(pages, 1):
        rows = sum(1 for p in page if p[0] == "row")
        print("  page %d: %d rows, %d of %d used, %d free"
              % (i, rows, sum(p[1] for p in page), CONTENT_H,
                 CONTENT_H - sum(p[1] for p in page)))
    for i, page in enumerate(pages, 1):
        img = draw_page(page, i, len(pages), row['name'], 'الكتيبة ١', '2026-12-17',
                        doc.get('perStart', ''), officer.get('ph', ''))
        target = "%s-p%d.png" % (out, i)
        img.save(target)
        print("wrote", target)


if __name__ == '__main__':
    main(sys.argv)
