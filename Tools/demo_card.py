import json, re, io, sys

# ---------------------------------------------------------------- port of the engines
def rd(x):
    return round(x * 100) / 100 if x >= 0 else -round(-x * 100) / 100

def piastre_shares(amount, count):
    if count <= 0: return []
    cents = int(round(abs(amount) * 100))
    base = cents // count
    left = cents % count
    return [ (base + (left if i == count - 1 else 0)) / 100 * (-1 if amount < 0 else 1)
             for i in range(count) ]

def meal_split(m):
    eaters = len(m.get('eaters', []))
    g = m.get('g') or {}
    guests = max(0, g.get('n', 0) or 0)
    if m.get('sub'): return ([0.0] * eaters, 0.0)
    units = eaters + guests
    if units <= 0: return ([], 0.0)
    cents = round(m.get('total', 0) * 100)
    base = cents // units
    heads = [base / 100] * eaters
    if eaters > 0:
        heads[eaters - 1] = (cents - base * (units - 1)) / 100
    per_head = base / 100 if eaters > 0 else (m.get('total', 0) / guests if guests else 0)
    return (heads, per_head)

def guest_cost(m):
    g = m.get('g') or {}
    n = g.get('n', 0) or 0
    if n <= 0 or m.get('sub'): return 0.0
    return round(n * meal_split(m)[1] * 100) / 100

def stock(d):
    qty, unit, ppu, lots, order = {}, {}, {}, {}, []
    ix = 0
    def ensure(n, u):
        if n not in qty:
            qty[n] = 0.0; unit[n] = u; ppu[n] = 0.0; lots[n] = []; order.append(n)
    for o in d.get('ost', []):
        if not o.get('n'): continue
        ensure(o['n'], o.get('u', ''))
        qty[o['n']] += o.get('q', 0)
        ppu[o['n']] = o.get('uv', 0)
        lots[o['n']].append([o.get('d', ''), ix, o.get('q', 0), o.get('uv', 0)]); ix += 1
    for b in d.get('buys', []):
        if not b.get('item'): continue
        if b.get('k') in ('m', 'gas'): continue
        ensure(b['item'], b.get('unit', ''))
        q = b.get('qty', 0)
        qty[b['item']] += q
        if q: ppu[b['item']] = b.get('total', 0) / q
        lots[b['item']].append([b.get('d', ''), ix, q, (b.get('total', 0) / q) if q else 0]); ix += 1
    used = dict(d.get('used', {}))
    for m in d.get('meals', []):
        for ing in m.get('ings', []):
            if ing.get('s') == 'i': continue
            used[ing.get('n')] = used.get(ing.get('n'), 0) + (ing.get('use') if ing.get('use') is not None else ing.get('q', 0))
    for w in d.get('waste', []):
        if w.get('src') == 'b':
            used[w['item']] = used.get(w['item'], 0) + w.get('qty', 0)
    adj = d.get('adj', {})
    for k in order:
        qty[k] = qty[k] - used.get(k, 0) + adj.get(k, 0)
    total = 0.0
    for k in order:
        s = sorted(lots[k], key=lambda x: (x[0], x[1]))
        bought = sum(x[2] for x in s)
        last = ppu.get(k, 0)
        cons = bought - qty[k]
        remaining = []
        for x in s:
            q = x[2]
            if cons > 0:
                t = min(q, cons); q -= t; cons -= t
            if q > 1e-9: remaining.append([x[0], x[1], q, x[3]])
        if cons < -1e-9: remaining.append(['', ix, -cons, last])
        val = sum(x[2] * x[3] for x in remaining)
        total += max(0.0, qty[k]) * (val / qty[k] if qty[k] > 1e-9 and val > 0 else ppu.get(k, 0))
    return total

def misc_inventory(d):
    rows = {}
    for key, item in d.get('mst', {}).items():
        r = rows.setdefault(key, dict(item=item.get('item', ''), open=0.0, openv=0.0, bq=0.0, bv=0.0, unit=item.get('unit', '')))
        r['open'] = item.get('q', 0); r['openv'] = item.get('v', 0)
        if item.get('unit'): r['unit'] = item['unit']
    for b in d.get('buys', []):
        if b.get('k') == 'm' and b.get('p', d.get('per')) == d.get('per'):
            key = 'b|' + b['item']
            r = rows.setdefault(key, dict(item=b['item'], open=0.0, openv=0.0, bq=0.0, bv=0.0, unit=b.get('unit', '')))
            if not r['item']: r['item'] = b['item']
            if not r['unit']: r['unit'] = b.get('unit', '')
            r['bq'] += b.get('qty', 0); r['bv'] += b.get('total', 0)
    out = {}
    mrem = d.get('mrem', {})
    for k, r in rows.items():
        available = r['open'] + r['bq']
        avg = (r['openv'] + r['bv']) / available if available > 0 else 0
        stored = mrem.get(k)
        remaining = 0 if stored is None else min(max(0, stored), available)
        out[k] = dict(available=available, avg=avg, remaining=remaining,
                      remainingValue=remaining * avg, usedValue=(available - remaining) * avg)
    return out

def misc_used(d):
    return sum(v['usedValue'] for v in misc_inventory(d).values())

def misc_total(d):
    return misc_used(d)

def fee_paid(d, o):
    rows = sum(x.get('a', 0) for x in d.get('deps', []) if x.get('o') == o['id'] and not x.get('folded'))
    if rows > 0.005: return rd(rows)
    return max(0, o.get('dep', 0) or 0)

def deposit_sum_cash_unfolded(d, oid):
    return rd(sum(max(0, x.get('a', 0)) for x in d.get('deps', [])
                  if x.get('o') == oid and x.get('cash') and not x.get('folded')))

def deposit_folded(d, o):
    return min(fee_paid(d, o), deposit_sum_cash_unfolded(d, o['id']))

def deposits_cash(d):
    """The drawer's fee money, read from the rows: a man who has left keeps his, because that money
    came in and his departure settlement is what took money out."""
    roll = {o['id'] for o in d.get('officers', [])}
    total = sum(deposit_folded(d, o) for o in d.get('officers', []))
    seen = []
    for row in d.get('deps', []):
        if row.get('cash') and not row.get('folded') and row.get('a', 0) > 0.005:
            oid = row.get('o')
            if oid in roll or oid in seen:
                continue
            seen.append(oid)
            total += deposit_sum_cash_unfolded(d, oid)
    return rd(total)

def deposits_standing(d):
    closed = {s['o'] for s in d.get('settle', []) if s.get('paid')}
    return sum(0.0 if o['id'] in closed else deposit_folded(d, o) for o in d.get('officers', []))

def guest_cash(d):
    return sum(guest_cost(m) for m in d.get('meals', []) if (m.get('g') or {}).get('mode') == 'c')

def shortage_in(d):
    return sum(p.get('a', 0) for s in d.get('short', []) for p in s.get('pays', []) if p.get('p') == d.get('per'))

def cash(d):
    paid_buys = sum(b.get('paid', 0) for b in d.get('buys', [])
                    if b.get('p', d.get('per')) == d.get('per') and not b.get('cu'))
    adv = sum(c.get('a', 0) for c in d.get('cl', []) if c.get('k') == 'adv' and c.get('p') == d.get('per'))
    ret = sum(c.get('a', 0) for c in d.get('cl', []) if c.get('k') == 'ret' and c.get('p') == d.get('per'))
    spends = sum(s.get('a', 0) for s in d.get('sp', []) if s.get('p') == d.get('per'))
    pays = sum(p.get('a', 0) for p in d.get('pays', []))
    return (d.get('cash0', 0) + guest_cash(d) + deposits_cash(d) + pays - paid_buys
            - adv + ret - spends + shortage_in(d))

def custody_balance(d, who):
    adv = sum(c.get('a', 0) for c in d.get('cl', []) if c.get('who') == who and c.get('k') == 'adv')
    ret = sum(c.get('a', 0) for c in d.get('cl', []) if c.get('who') == who and c.get('k') == 'ret')
    spent = sum(b.get('paid', 0) for b in d.get('buys', []) if b.get('cu') == who)
    tr_out = sum(c.get('a', 0) for c in d.get('cl', []) if c.get('who') == who and c.get('k') == 'tr')
    tr_in = sum(c.get('a', 0) for c in d.get('cl', []) if c.get('to') == who and c.get('k') == 'tr')
    written = sum(c.get('a', 0) for c in d.get('cl', []) if c.get('who') == who and c.get('k') == 'wo')
    old = sum(c.get('a', 0) for c in d.get('cl', []) if c.get('who') == who and c.get('k') == 'oadv')
    return adv - ret - spent - tr_out + tr_in - written + old

def custody_names(d):
    names = set(c.get('who', '') for c in d.get('cl', []))
    names |= set(c.get('to', '') for c in d.get('cl', []) if c.get('to'))
    names |= set(b.get('cu', '') for b in d.get('buys', []) if b.get('cu'))
    return set(n for n in names if n and n.strip())

def custody_held(d):
    return sum(custody_balance(d, n) for n in custody_names(d))

def waste_distributed(d):
    return sum(w.get('v', 0) for w in d.get('waste', []) if w.get('mode') == 'd' and w.get('p', d.get('per')) == d.get('per'))

def waste_loss(d):
    return sum(w.get('v', 0) for w in d.get('waste', []) if w.get('mode') == 'l' and w.get('p', d.get('per')) == d.get('per'))

def gas_balance(d):
    cyl = sum(0 if c.get('closed') else c.get('remainingCents', 0) / 100 for c in d.get('gasCylinders', []))
    old = sum(g.get('q', 0) * g.get('uv', 0) for g in d.get('ogas', []))
    return rd(cyl + old)

def free_guests(d):
    return sum(guest_cost(m) for m in d.get('meals', []) if (m.get('g') or {}).get('mode') == 'f')

def departed_owed(d):
    return sum(rd(g.get('a', 0)) for g in d.get('offGone', []) if g.get('how') == 'debt')

def accounts(d):
    roll = [o['id'] for o in d.get('officers', [])]
    settled = [s['o'] for s in d.get('settle', []) if s.get('paid')]
    period = sorted(roll + [x for x in settled if x not in roll])
    n = len(period)
    subs_total = sum(m.get('total', 0) for m in d.get('meals', []) if m.get('sub'))
    indirect = misc_total(d)
    pool = piastre_shares(indirect, n)
    subs = piastre_shares(subs_total, n)
    share_by = {period[i]: pool[i] for i in range(min(len(pool), n))}
    sub_by = {period[i]: subs[i] for i in range(min(len(subs), n))}
    own, meal_count, gas_by = {}, {}, {}
    for m in d.get('meals', []):
        heads, _ = meal_split(m)
        for i, oid in enumerate(m.get('eaters', [])):
            meal_count[oid] = meal_count.get(oid, 0) + 1
            if not m.get('sub') and i < len(heads):
                own[oid] = own.get(oid, 0) + heads[i]
            gas_by[oid] = gas_by.get(oid, 0) + (sum(gs.get('cents', 0) for gs in m.get('gasShares', []) if gs.get('id') == oid) / 100)
        g = m.get('g') or {}
        if g.get('mode') == 'o' and not m.get('sub') and g.get('host'):
            own[g['host']] = own.get(g['host'], 0) + guest_cost(m)
    waste_by = {}
    wd = waste_distributed(d)
    cents = int(round(abs(wd) * 100))
    weights = [(oid, meal_count.get(oid, 0)) for oid in period]
    ssum = sum(w for _, w in weights)
    if cents and ssum > 0:
        parts, usedc = [], 0
        for oid, w in weights:
            if w > 0:
                c = int(round(cents * w / ssum - 0.5))  # floor
                c = int((cents * w / ssum) // 1)
                parts.append((oid, c)); usedc += c
        if parts:
            parts[-1] = (parts[-1][0], parts[-1][1] + cents - usedc)
            for oid, c in parts: waste_by[oid] = c / 100 * (-1 if wd < 0 else 1)
    rows = []
    closed = {s['o'] for s in d.get('settle', []) if s.get('paid')}
    for o in d.get('officers', []):
        nc = share_by.get(o['id'], 0) + waste_by.get(o['id'], 0) + gas_by.get(o['id'], 0)
        officer_share = sub_by.get(o['id'], 0) + nc
        opening = d.get('open', {}).get(o['id'], 0) + sum(x.get('a', 0) for x in d.get('odue', []) if x.get('o') == o['id'])
        paid = sum(p.get('a', 0) for p in d.get('pays', []) if p.get('o') == o['id'])
        total = own.get(o['id'], 0) + officer_share + opening
        fp = fee_paid(d, o)
        is_closed = o['id'] in closed
        rows.append(dict(id=o['id'], name=o.get('name', ''), own=own.get(o['id'], 0),
                         meals=meal_count.get(o['id'], 0), gas=gas_by.get(o['id'], 0),
                         nc=nc, share=officer_share, opening=opening, paid=paid, total=total,
                         balance=0 if is_closed else total - paid,
                         feePaid=fp, standing=0 if is_closed else total - paid - fp))
    return rows, n, subs_total, indirect

def card(d):
    rows, n, subs_total, indirect = accounts(d)
    st = stock(d)
    owe = sum(r['balance'] for r in rows) + departed_owed(d)
    owe_gross = sum(max(0, r['balance']) for r in rows) + max(0, departed_owed(d))
    owe_credit = sum(min(0, r['balance']) for r in rows) + min(0, departed_owed(d))
    supplier = sum(max(0, v) for v in debts(d).values())
    misc = sum(v['remainingValue'] for v in misc_inventory(d).values())
    assets = [('cash', cash(d)), ('stock', st), ('misc', misc), ('gas', gas_balance(d)),
              ('custody', custody_held(d)), ('shortages', shortages_owed(d)),
              ('owedGross', owe_gross), ('owedCredit', owe_credit)]
    a_total = rd(sum(v for _, v in assets))
    aleyya = supplier
    mess = rd(a_total - aleyya)
    collected = deposits_standing(d)
    carried = rd(d.get('ob', 0))
    mine = rd(collected + carried - waste_loss(d) - free_guests(d))
    return dict(assets=assets, liyya=a_total, aleyya=aleyya, mess=mess, collected=collected,
                carried=carried, wasteLoss=waste_loss(d), freeGuests=free_guests(d),
                mineTotal=mine, difference=rd(mess - mine), owe=owe, stock=st, misc=misc,
                supplier=supplier, depositsCash=deposits_cash(d))

def shortages_owed(d):
    tot = 0.0
    for s in d.get('short', []):
        paid = sum(p.get('a', 0) for p in s.get('pays', []))
        got = sum(g.get('v', 0) for g in s.get('got', []))
        tot += max(0, s.get('total', 0) - paid - got)
    return tot

def debts(d):
    m = {}
    for x in d.get('odebt', []):
        if x.get('who'): m[x['who']] = m.get(x['who'], 0) + x.get('a', 0)
    for b in d.get('buys', []):
        if b.get('who'): m[b['who']] = m.get(b['who'], 0) + b.get('total', 0) - b.get('paid', 0)
    for s in d.get('sp', []):
        if s.get('k') != 'settle': m[s.get('who', '')] = m.get(s.get('who', ''), 0) - s.get('a', 0)
    return m

def demo():
    s = io.open('Sufra/DemoData.swift', encoding='utf-8').read()
    m = re.search(r'document = """\n(.*?)\n\s*"""', s, re.S)
    return json.loads(m.group(1).replace('\\"', '"'))

if __name__ == '__main__':
    d = demo()
    c = card(d)
    for k, v in c['assets']:
        print('%-10s %10.2f' % (k, v))
    print('supplier  %10.2f' % c['supplier'])
    print('liyya %10.2f  aleyya %8.2f  mess %10.2f' % (c['liyya'], c['aleyya'], c['mess']))
    print('collected %8.2f carried %10.2f waste %6.2f guests %6.2f mine %10.2f diff %8.2f'
          % (c['collected'], c['carried'], c['wasteLoss'], c['freeGuests'], c['mineTotal'], c['difference']))
    rows, n, subs, indirect = accounts(d)
    for r in rows:
        print('%s bal %.2f fee %.2f stand %.2f own %.2f nc %.2f share %.2f open %.2f paid %.2f'
              % (r['name'], r['balance'], r['feePaid'], r['standing'], r['own'], r['nc'], r['share'], r['opening'], r['paid']))
    print('miscUsed %.2f miscTotal %.2f' % (misc_used(d), misc_total(d)))
    print('carried needed %.2f' % rd(c['mess'] - c['collected'] + c['wasteLoss'] + c['freeGuests']))


# ---------------------------------------------------------------- side A, as the card draws it
def opening_stock_value(d):
    return sum(o.get('q', 0) * o.get('uv', 0) for o in d.get('ost', []))

def ogas_value(d):
    return sum(g.get('q', 0) * g.get('uv', 0) for g in d.get('ogas', []))

def departed_fees(d):
    """أساسي ضابط مشي: the fee money the drawer still holds for men off the roll."""
    roll = {o['id'] for o in d.get('officers', [])}
    seen, total = [], 0.0
    for row in d.get('deps', []):
        if row.get('cash') and not row.get('folded') and row.get('a', 0) > 0.005:
            oid = row.get('o')
            if oid in roll or oid in seen:
                continue
            seen.append(oid)
            total += deposit_sum_cash_unfolded(d, oid)
    return rd(total)

def sides(d, stock_value=None):
    """Mirror of BalanceEngine.sides: the one list of terms the closing card is built from."""
    st = stock(d) if stock_value is None else stock_value
    rows, n, subs_total, indirect = accounts(d)
    owe = sum(r['balance'] for r in rows) + departed_owed(d)
    owe_gross = sum(max(0, r['balance']) for r in rows) + max(0, departed_owed(d))
    owe_credit = sum(min(0, r['balance']) for r in rows) + min(0, departed_owed(d))
    supplier = sum(max(0, v) for v in debts(d).values())
    misc = sum(v['remainingValue'] for v in misc_inventory(d).values())
    assets = [
        ('كاش في الخزنة', cash(d)),
        ('بضاعة في المخزن', st),
        ('نثريات متبقية', misc),
        ('غاز متبقي في الأنبوبة', gas_balance(d)),
        ('عهد بره الخزنة', custody_held(d)),
        ('عجز مستحق على العساكر', shortages_owed(d)),
        ('اللي على الضباط قبل أساسي الميس', owe_gross),
        ('أرصدة ليهم عند الميس', owe_credit),
    ]
    if abs(rd(departed_owed(d))) > 0.005:
        assets.append(('اللي على ضابط مشي (دين مسجل عليه)', rd(departed_owed(d))))
    if abs(departed_fees(d)) > 0.005:
        assets.append(('أساسي ضابط مشي — اتصرف في حسابه', departed_fees(d)))
    sources = [
        ('أساسي الميس اللي دخل الخزنة', deposits_standing(d)),
        ('رصيد مرحّل من الشهر اللي فات', rd(d.get('ob', 0))),
        ('ديون الموردين (بضاعة اتدفعتش)', supplier),
        ('− هالك وتالف', -waste_loss(d)),
        ('− ضيوف على الميس', -free_guests(d)),
    ]
    a_total = rd(sum(v for _, v in assets))
    s_total = rd(sum(v for _, v in sources))
    return dict(assets=assets, sources=sources, assetsTotal=a_total, sourcesTotal=s_total,
                gap=rd(a_total - s_total), owe=owe, supplier=supplier, stock=st, misc=misc)

def banner(d):
    """Mirror of OpeningBalanceView's own second sum: assets, maisBase and the difference."""
    cash0 = d.get('cash0', 0)
    st = opening_stock_value(d)
    gas = ogas_value(d)
    hands = sum(c.get('a', 0) for c in d.get('cl', []) if c.get('k') == 'oadv')
    dues = sum(x.get('a', 0) for x in d.get('odue', []))
    short = sum(s.get('total', 0) for s in d.get('short', []))
    assets = rd(cash0 + st + gas + hands + dues + short)
    mais = deposits_cash(d)
    debt = sum(x.get('a', 0) for x in d.get('odebt', []))
    return dict(cash0=cash0, stock=st, gas=gas, hands=hands, dues=dues, shortages=short,
                assets=assets, mais=mais, debt=debt, gap=rd(mais + debt - assets))

# ---------------------------------------------------------------- settle / restore, as the app does them
def settle_one(d, oid, sid='sx', day='2026-12-20'):
    """Mirror of SettleEngine.markedPaid: the record, its movement, and the man off the roll."""
    out = json.loads(json.dumps(d))
    rows, n, _, _ = accounts(out)
    row = [r for r in rows if r['id'] == oid][0]
    net = rd(row['standing'])
    officer = [o for o in out['officers'] if o['id'] == oid][0]
    rec = dict(id=sid, o=oid, n=officer.get('name', ''), net=net, feePaid=rd(row['feePaid']),
               feeProrated=rd(row['feePaid']), at=1766000000000, paid=True, d=day,
               why='تصفية ' + officer.get('name', ''), row=dict(officer))
    if net > 0.005:
        out.setdefault('pays', []).append(dict(id='settle:' + sid, o=oid, a=net, d=day,
                                               why=rec['why'], n=officer.get('name', '')))
    elif net < -0.005:
        out.setdefault('sp', []).append(dict(id='settle:' + sid, who=officer.get('name', ''),
                                             a=-net, k='settle', d=day, p=out.get('per'),
                                             why=rec['why']))
    out.setdefault('settle', []).append(rec)
    out['officers'] = [o for o in out['officers'] if o['id'] != oid]
    return out

def restore(d, sid):
    """Mirror of SettleEngine.restored as it stands today."""
    out = json.loads(json.dumps(d))
    rows = out.get('settle', [])
    rec = [s for s in rows if s.get('id') == sid][0]
    mv = 'settle:' + sid
    out['pays'] = [p for p in out.get('pays', []) if p.get('id') != mv]
    out['sp'] = [s for s in out.get('sp', []) if s.get('id') != mv]
    out.setdefault('officers', []).append(rec['row'])
    out['settle'] = [s for s in rows if s.get('id') != sid]
    return out

def restore_keep(d, sid):
    """«رجّعه» with the money left where it is: the movement becomes an ordinary row on his account,
    the record goes, and he is back on the roll as he was."""
    out = json.loads(json.dumps(d))
    rows = out.get('settle', [])
    rec = [s for s in rows if s.get('id') == sid][0]
    mv = 'settle:' + sid
    keep = 'restore:' + sid
    for p in out.get('pays', []):
        if p.get('id') == mv:
            p['id'] = keep
    for s in out.get('sp', []):
        if s.get('id') == mv:
            s['id'] = keep
    out.setdefault('officers', []).append(rec['row'])
    out['settle'] = [s for s in rows if s.get('id') != sid]
    return out
