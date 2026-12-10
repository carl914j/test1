"""Notoriety (0.8): checks the ladder's numbers and the mansion's alarm floor without GameMaker.

    python3 tools/notoriety_sim.py            # the ladder table and the escape check; exit 1 on a failure
    python3 tools/notoriety_sim.py --step 4   # walk grid in room px (default 4)

What it mirrors (keep it in step with the GML; the numbers are read from the #macro lines):
  * run_start (scr_run): picks = notoriety_picks(N) (3 + up_picks, N2+: one less, at least 1),
    cut = run_start_cut(N) (run_fence_cut, N4+: NOTORIETY_CUT less, never below NOTORIETY_CUT_FLOOR).
  * perk_house_start: N2+ one free coin less (floor 0), then Deep Pockets +1.
  * notoriety_alarm_time (scr_run, used by security_alarm_time): ALARM_TIME / TWIST_TRIGGER_ALARM,
    N3+ minus the cuts, and in the mansion never below NOTORIETY_ALARM_FLOOR at every level.
  * run_end: a win pays the cash x (1 + NOTORIETY_PAY x N) and +N REP; a win at the top level
    unlocks the next one (notoriety_unlock).
  * map_twist_chance / map_double_col (scr_map): N1+ 0.75 and column 2; N5 mansion: ['trigger'].
  * Case the Mansion (1.1): the Inside man twist adds INTEL_INSIDER_TIME after the floor (15 s at
    every level, stacking with the N5 Hair trigger) and no house but the mansion can get it; and an
    intel pacing table (house_rate's +1 at rank A/S, +1 per filled order, cap INTEL_MAX).

THE ESCAPE CHECK. The mansion is the only house with a twist forced on it (N5: Hair trigger), and
N3 shortens every alarm. On reach.RoomData's walk grid (the burglar's 22 x 12 feet box against
walls, furniture and safes, like reach.py) it measures the shortest walk from the vault (the
o_safe "Diamonds", from any spot within the 52 px use range) to the o_exit, 8 ways (diagonals at
the same speed, no corner cutting), at the walk speed of 3 px per frame (style25_player_setup),
60 frames a second. Doors count as open (the burglar came in through them) and lasers as
passable (the alarm is already ringing). The same for every o_item, as information.
The rule: the vault-to-exit walk must take at most 80% of the mansion's alarm at every level, so
NOTORIETY_ALARM_FLOOR must be at least ceil(walk / 0.8). Exit 1 if it is not.
"""
import os, sys, re, math, heapq, argparse
TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
P = os.path.dirname(TOOLS)
import numpy as np
from reach import RoomData, rect, prop_foot, safe_rect, fill, FEET_W, FEET_H, PICKUP

FPS = 60
WALK_SPEED = 3          # style25_player_setup: move_speed = 3 (px per frame)
ESCAPE_SHARE = 0.8      # the walk may take at most this share of the alarm
FAILS = []


def check(ok, what):
    if not ok:
        FAILS.append(what)
        print('   FAIL ' + what)


def gml_macro(script, name):
    txt = open(os.path.join(P, 'scripts', script, script + '.gml')).read()
    m = re.search(r'#macro\s+' + name + r'\s+([0-9.]+)', txt)
    assert m, 'macro %s not found in %s' % (name, script)
    v = float(m.group(1))
    return int(v) if v == int(v) else v


M = {n: gml_macro('scr_run', n) for n in (
    'NOTORIETY_MAX', 'NOTORIETY_TWIST_CHANCE', 'NOTORIETY_DOUBLE_COL', 'NOTORIETY_ALARM_CUT',
    'NOTORIETY_TRIGGER_CUT', 'NOTORIETY_CUT', 'NOTORIETY_CUT_FLOOR', 'NOTORIETY_PAY', 'NOTORIETY_ALARM_FLOOR')}
ALARM_TIME = gml_macro('scr_security', 'ALARM_TIME')
TWIST_TRIGGER_ALARM = gml_macro('scr_map', 'TWIST_TRIGGER_ALARM')
TWIST_CHANCE = gml_macro('scr_map', 'TWIST_CHANCE')
TWIST_DOUBLE_COL = gml_macro('scr_map', 'TWIST_DOUBLE_COL')
COIN_START = gml_macro('scr_stealth', 'COIN_START')
INTEL = {n: gml_macro('scr_run', n) for n in (
    'INTEL_MAX', 'INTEL_CASH', 'INTEL_INSIDER_TIME', 'INTEL_COST_PLAN', 'INTEL_COST_INSIDER', 'INTEL_COST_FENCE')}
ORDER_CHANCE = gml_macro('scr_map', 'ORDER_CHANCE')


# ------------------------------------------------------------------ ports of the GML

def notoriety_picks(n, up_picks=0):
    picks = 3 + up_picks
    if n >= 2:
        picks = max(1, picks - 1)
    return picks


def run_fence_cut(up_cut=0):
    return 0.8 + 0.05 * min(up_cut, 4)


def run_start_cut(n, up_cut=0):
    cut = run_fence_cut(up_cut)
    if n >= 4:
        cut = max(M['NOTORIETY_CUT_FLOOR'], cut - M['NOTORIETY_CUT'])
    return cut


def house_coins(n, deep_pockets=False, bought=0):
    """house_start (COIN_START + bought coins), then perk_house_start."""
    coins = COIN_START + bought
    if n >= 2:
        coins = max(0, coins - 1)
    if deep_pockets:
        coins += 1
    return coins


def security_alarm_time(n, trigger, room='', insider=False):
    t = TWIST_TRIGGER_ALARM if trigger else ALARM_TIME
    if n >= 3:
        t -= M['NOTORIETY_TRIGGER_CUT'] if trigger else M['NOTORIETY_ALARM_CUT']
    if room == 'h_mansion':                  # the floor holds at every level (N0 included)
        t = max(t, M['NOTORIETY_ALARM_FLOOR'])
    if insider:                              # Inside man (1.1): on top of the floor
        t += INTEL['INTEL_INSIDER_TIME']
    return t


def notoriety_pay(n):
    return 1 + M['NOTORIETY_PAY'] * n


def run_end(save, n, won, cash, rep_gain):
    """Returns the new save after run_end (stash, rep, notoriety_max) and notoriety_unlocked."""
    save = dict(save)
    keep = notoriety_pay(n) if won else 0.25
    save['stash'] += round(cash * keep)
    save['rep'] += rep_gain + (n if won else 0)
    unlocked = 0
    if won and n == save['notoriety_max'] and save['notoriety_max'] < M['NOTORIETY_MAX']:
        save['notoriety_max'] += 1
        unlocked = save['notoriety_max']
    return save, unlocked


# ------------------------------------------------------------------ the tables

def table_ladder():
    print('== The ladder (no upgrades bought; fence with 4 upgrades in brackets)')
    print('   level twist    | alarm  mansion | picks | coins (Deep P.) | cut        | win pays | win REP | map twists')
    for n in range(M['NOTORIETY_MAX'] + 1):
        for trig in (False, True):
            a = security_alarm_time(n, trig)
            am = security_alarm_time(n, n >= 5, 'h_mansion')
            chance = M['NOTORIETY_TWIST_CHANCE'] if n >= 1 else TWIST_CHANCE
            dcol = M['NOTORIETY_DOUBLE_COL'] if n >= 1 else TWIST_DOUBLE_COL
            print('   N%d    %-8s | %2d s   %2d s%s | %d     | %d (%d)           | %3.0f%% (%3.0f%%) | x%.2f    | +%d      | %.0f%%, doubles col %d%s' % (
                n, 'trigger' if trig else '-', a, am, '*' if n >= 5 else ' ', notoriety_picks(n), house_coins(n),
                house_coins(n, True), run_start_cut(n) * 100, run_start_cut(n, 4) * 100, notoriety_pay(n), n,
                chance * 100, dcol, ', mansion: trigger' if n >= 5 else ''))
    print('   (* the mansion has the Hair trigger at N5; its alarm is floored at %d s at every level)' % M['NOTORIETY_ALARM_FLOOR'])
    # the levers, level by level
    check(security_alarm_time(0, False) == 10 and security_alarm_time(0, True) == 6, 'N0 alarm 10 / 6')
    check(security_alarm_time(3, False) == 8 and security_alarm_time(3, True) == 5, 'N3 alarm 8 / 5')
    check(security_alarm_time(2, False) == 10, 'N2 must not cut the alarm')
    check(notoriety_picks(1) == 3 and notoriety_picks(2) == 2 and notoriety_picks(2, 5) == 7, 'picks 3 / 2 / 7')
    check(house_coins(1) == 2 and house_coins(2) == 1 and house_coins(2, True) == 2, 'coins 2 / 1 / 2 with Deep Pockets')
    check(abs(run_start_cut(3) - 0.8) < 1e-9 and abs(run_start_cut(4) - 0.7) < 1e-9, 'cut 80% / 70%')
    check(abs(run_start_cut(4, 4) - 0.9) < 1e-9, 'cut with 4 upgrades at N4: 90%')
    check(all(run_start_cut(n, u) >= M['NOTORIETY_CUT_FLOOR'] for n in range(6) for u in range(5)), 'cut floor')
    check(run_start_cut(5, 4) + 0.05 < 0.999, 'Fence Friend must still be offered at N4+ with 4 upgrades')
    check(abs(notoriety_pay(3) - 1.45) < 1e-9 and abs(notoriety_pay(5) - 1.75) < 1e-9, 'payout x1.45 at N3')


def table_unlock():
    print('== Unlock rule (run_end): a win at the top level unlocks the next one')
    save = dict(stash=0, rep=0, notoriety_max=0)
    log = []
    # lose, win N0 (-> N1), win N0 again (nothing), win N1 (-> N2), bust at N2, win N2..N5
    for n, won in ((0, False), (0, True), (0, True), (1, True), (2, False), (2, True), (3, True), (4, True), (5, True), (5, True)):
        before = save['notoriety_max']
        save, unlocked = run_end(save, n, won, 1000, 2)
        log.append('N%d %s -> max %d%s' % (n, 'win ' if won else 'lose', save['notoriety_max'],
                                           ' (unlocked N%d)' % unlocked if unlocked else ''))
        if won and n == before and before < M['NOTORIETY_MAX']:
            check(unlocked == before + 1, 'a win at the top level must unlock the next')
        else:
            check(unlocked == 0, 'only a win at the top level unlocks (N%d %s)' % (n, won))
    for line in log:
        print('   ' + line)
    check(save['notoriety_max'] == M['NOTORIETY_MAX'], 'the ladder must end at N%d' % M['NOTORIETY_MAX'])
    s1, _ = run_end(dict(stash=0, rep=0, notoriety_max=3), 3, True, 1000, 2)
    s2, _ = run_end(dict(stash=0, rep=0, notoriety_max=3), 3, False, 1000, 2)
    print('   cash $1000, rank REP 2 at N3: win -> +$%d +%d REP; bust -> +$%d +%d REP' % (s1['stash'], s1['rep'], s2['stash'], s2['rep']))
    check(s1['stash'] == 1450 and s1['rep'] == 5, 'N3 win pays 1450 and 5 REP')
    check(s2['stash'] == 250 and s2['rep'] == 2, 'a bust keeps a quarter and no bonus REP')


# ------------------------------------------------------------------ the escape check

def walk_field(name, step):
    """Dijkstra from the exit over the feet grid: returns (R, dist px per cell, cell centre x / y arrays, free)."""
    R = RoomData(P, name)
    W, H = int(R.W), int(R.H)
    block = np.zeros((H, W), bool)
    for i, pr in R.of('o_wall25'):
        fill(block, rect(i))
    for i, pr in R.of('o_prop25'):
        fill(block, prop_foot(i, pr, R.cat))
    for i, pr in R.of('o_safe'):
        fill(block, safe_rect(i))
    s = np.zeros((H + 1, W + 1), np.int64)
    s[1:, 1:] = block.astype(np.int64).cumsum(0).cumsum(1)
    nx, ny = (W - FEET_W) // step + 1, (H - FEET_H) // step + 1
    gy, gx = np.mgrid[0:ny, 0:nx]
    X, Y = gx * step, gy * step
    free = (s[Y + FEET_H, X + FEET_W] - s[Y, X + FEET_W] - s[Y + FEET_H, X] + s[Y, X]) == 0
    dist = np.full((ny, nx), np.inf)
    pq = []
    for i, pr in R.of('o_exit'):
        x1, y1, x2, y2 = rect(i)
        on = free & (X < x2) & (X + FEET_W > x1) & (Y < y2) & (Y + FEET_H > y1)
        for a, b in zip(*np.nonzero(on)):
            dist[a, b] = 0.0
            pq.append((0.0, int(a), int(b)))
    heapq.heapify(pq)
    moves = [(1, 0, 1.0), (-1, 0, 1.0), (0, 1, 1.0), (0, -1, 1.0)] + \
            [(dy, dx, math.sqrt(2)) for dy in (1, -1) for dx in (1, -1)]
    while pq:
        c, a, b = heapq.heappop(pq)
        if c > dist[a, b]:
            continue
        for dy, dx, w in moves:
            a2, b2 = a + dy, b + dx
            if not (0 <= a2 < ny and 0 <= b2 < nx) or not free[a2, b2]:
                continue
            if dy and dx and not (free[a, b2] and free[a2, b]):
                continue        # no cutting corners: the burglar slides along walls
            c2 = c + w * step
            if c2 < dist[a2, b2]:
                dist[a2, b2] = c2
                heapq.heappush(pq, (c2, a2, b2))
    return R, dist, X + FEET_W / 2, Y + FEET_H / 2, free


def seconds(px):
    return px / WALK_SPEED / FPS


def escape_from(dist, cx, cy, free, box):
    """The shortest walk (px) to the exit from a spot whose feet centre is within the use range of box."""
    a, b, c, d = box
    near = np.hypot(cx - np.clip(cx, a, c), cy - np.clip(cy, b, d)) < PICKUP - 2
    m = free & near & np.isfinite(dist)
    return float(dist[m].min()) if m.any() else None


def table_escape(step):
    print('== Mansion escape check (walk %d px/frame, grid %d px, doors open, lasers passable)' % (WALK_SPEED, step))
    R, dist, cx, cy, free = walk_field('h_mansion', step)
    vault = None
    rows = []
    for i, pr in R.of('o_safe'):
        px = escape_from(dist, cx, cy, free, safe_rect(i))
        rows.append(('safe ' + pr.get('item_name', '?'), px))
        if pr.get('item_name') == 'Diamonds':
            vault = px
    for i, pr in R.of('o_item'):
        x1, y1, x2, y2 = rect(i)
        c = ((x1 + x2) / 2, (y1 + y2) / 2)
        rows.append(('item ' + pr.get('item_name', '?'), escape_from(dist, cx, cy, free, (c[0], c[1], c[0], c[1]))))
    check(vault is not None, 'the mansion vault (o_safe Diamonds) cannot reach the exit')
    if vault is None:
        return
    need = math.ceil(seconds(vault) / ESCAPE_SHARE)
    print('   %-26s %6s %7s | alarm share without the floor: 10 s / N3 8 s / N3+trigger 5 s' % ('from', 'px', 'walk'))
    for label, px in sorted(rows, key=lambda r: -1 if r[1] is None else r[1]):
        if px is None:
            print('   %-26s   not reachable' % label)
            continue
        t = seconds(px)
        print('   %-26s %6.0f %5.2f s | %4.0f%% / %4.0f%% / %4.0f%%' % (label, px, t, 100 * t / 10, 100 * t / 8, 100 * t / 5))
    print('   vault to exit: %.2f s -> the alarm must give at least %.2f / %.1f = %.2f s, rounded up %d s' % (
        seconds(vault), seconds(vault), ESCAPE_SHARE, seconds(vault) / ESCAPE_SHARE, need))
    print('   NOTORIETY_ALARM_FLOOR = %d (scr_run); mansion alarm per level:' % M['NOTORIETY_ALARM_FLOOR'])
    for n in range(M['NOTORIETY_MAX'] + 1):
        a = security_alarm_time(n, n >= 5, 'h_mansion')
        share = seconds(vault) / a
        ok = share <= ESCAPE_SHARE
        print('     N%d: %2d s, vault walk = %3.0f%% of it %s' % (n, a, 100 * share, 'ok' if ok else 'TOO SHORT'))
        check(ok, 'N%d: the mansion alarm (%d s) is shorter than vault-to-exit / %.1f' % (n, a, ESCAPE_SHARE))
        if n > 0:
            before = security_alarm_time(n - 1, n - 1 >= 5, 'h_mansion')
            check(a <= before, 'N%d: the mansion alarm (%d s) is longer than at N%d (%d s)' % (n, a, n - 1, before))
    check(M['NOTORIETY_ALARM_FLOOR'] >= need, 'NOTORIETY_ALARM_FLOOR %d < %d' % (M['NOTORIETY_ALARM_FLOOR'], need))
    # The other houses (info): their biggest safe to the exit against the N3 alarm (8 s, 5 with the trigger)
    print('   other houses (info, no floor there): biggest safe to the exit vs the N3 alarm')
    for name in ('h_cottage', 'h_townhouse', 'h_apartment'):
        R2, d2, cx2, cy2, f2 = walk_field(name, step)
        safes = sorted(R2.of('o_safe'), key=lambda ip: -float(ip[1].get('item_value', 1)))
        if not safes:
            print('     %-12s no safe' % name)
            continue
        i, pr = safes[0]
        px = escape_from(d2, cx2, cy2, f2, safe_rect(i))
        if px is None:
            print('     %-12s safe %s: no walk to the exit found' % (name, pr.get('item_name', '?')))
            continue
        t = seconds(px)
        print('     %-12s safe %-14s %5.2f s = %3.0f%% of 8 s, %3.0f%% of 5 s' % (name, pr.get('item_name', '?'), t, 100 * t / 8, 100 * t / 5))


# ------------------------------------------------------------------ Case the Mansion (1.1)

def table_insider():
    """The Inside man twist (bought on the CASE THE MANSION panel): +INTEL_INSIDER_TIME on the
    mansion's alarm, after the floor, stacking with the N5 Hair trigger; and only the mansion
    can ever have it (the map never rolls it; the panel only opens for the boss stop)."""
    print('== Inside man (security_alarm_time + INTEL_INSIDER_TIME)')
    want = M['NOTORIETY_ALARM_FLOOR'] + INTEL['INTEL_INSIDER_TIME']
    for n in range(M['NOTORIETY_MAX'] + 1):
        trig = n >= 5                        # N5: the mansion has ['trigger'] and the bought 'insider' stacks
        plain = security_alarm_time(n, trig, 'h_mansion')
        ins = security_alarm_time(n, trig, 'h_mansion', insider=True)
        print('   N%d mansion%s: %2d s, with Inside man %2d s' % (n, ' (Hair trigger)' if trig else '', plain, ins))
        check(ins == want, 'N%d: the mansion with Inside man gives %d s, not %d' % (n, ins, want))
        check(ins == plain + INTEL['INTEL_INSIDER_TIME'], 'N%d: Inside man does not add %d s' % (n, INTEL['INTEL_INSIDER_TIME']))
    # only the mansion can get it: the GML never rolls it ...
    gml_map = open(os.path.join(P, 'scripts', 'scr_map', 'scr_map.gml')).read()
    gml_run = open(os.path.join(P, 'scripts', 'scr_run', 'scr_run.gml')).read()
    pools = re.findall(r'_bane \? (\[[^\]]*\]) : (\[[^\]]*\])', gml_map)
    check(len(pools) == 1, 'map_roll_twist: the twist pools were not found in scr_map.gml')
    check(all('insider' not in p for pair in pools for p in pair), 'map_roll_twist can roll "insider"')
    roll = gml_map[gml_map.index('function map_roll_mods'):gml_map.index('function map_roll_big_fish')]
    check('insider' not in roll, 'map_roll_mods mentions "insider"')
    valid = gml_map[gml_map.index('function map_mod_valid'):gml_map.index('function map_mod_is_bane')]
    check('insider' not in valid, 'map_mod_valid accepts "insider"')
    # the house-start banner at N5 (Hair trigger + Inside man): the trigger line already shows the
    # 15 s, so the insider line must say the 3 s are inside it (no "15 s" + "3 s more" = 18 s read)
    text = gml_map[gml_map.index('function map_mod_text'):]
    ins_case = text[text.index('case "insider":'):text.index('return "";')]
    check('house_mod_is("trigger")' in ins_case and 's above' in ins_case,
          'map_mod_text("insider") must not read as extra seconds on top of the Hair trigger line')
    enter = gml_run[gml_run.index('function map_enter('):gml_run.index('function map_enter_go(')]
    check('kind == "boss"' in enter and 'intel_panel_open' in enter, 'map_enter must open the panel only for the boss stop')
    # ... and neither does the Python copy of the map (render_map.py), over many maps
    import render_map
    rules = render_map.Rules(runs=3, notoriety=5)
    houses = 0
    for seed in range(300):
        m, _ = render_map.build(seed, rules)
        for nd in m or []:
            mods = render_map.mods_of(nd['mod'])
            check('insider' not in mods, 'seed %d: %s rolled "insider"' % (seed, nd['room']))
            houses += 1 if nd['kind'] == 'house' else 0
    print('   "insider" in map_roll_twist / map_roll_mods / map_mod_valid: no; in 300 N5 maps (%d houses): none' % houses)


def table_intel(runs=20000, seed=7):
    """Intel pacing: what you hold at the mansion after 3 or 4 houses (house_rate: +1 at rank A/S,
    +1 for a filled order, held at most INTEL_MAX). Assumed mixes (no rank model here): a house
    carries an order with ORDER_CHANCE; rank A/S and order fill rates per player type."""
    import random
    print('== Intel pacing at the mansion (Monte Carlo, %d runs each; orders on %.0f%% of houses)' % (runs, ORDER_CHANCE * 100))
    print('   player             A/S   fill |  3 houses: avg  0/1/2/3 share      |  4 houses: avg  0/1/2/3 share')
    rnd = random.Random(seed)
    avgs = {}
    for name, a_s, fill in (('assumed (spec)', 0.35, 0.5), ('new player', 0.15, 0.3), ('pro', 0.6, 0.75)):
        cells = []
        for h in (3, 4):
            dist = [0] * (INTEL['INTEL_MAX'] + 1)
            total = 0
            for _ in range(runs):
                intel = 0
                for _ in range(h):
                    gain = (1 if rnd.random() < a_s else 0) + (1 if rnd.random() < ORDER_CHANCE and rnd.random() < fill else 0)
                    intel += max(0, min(gain, INTEL['INTEL_MAX'] - intel))
                dist[intel] += 1
                total += intel
            avg = total / runs
            avgs[(name, h)] = avg
            cells.append('%.2f  %s' % (avg, ' '.join('%3.0f%%' % (100 * d / runs) for d in dist)))
        print('   %-16s  %3.0f%%  %3.0f%% |  %s |  %s' % (name, a_s * 100, fill * 100, cells[0], cells[1]))
    lo, hi = avgs[('assumed (spec)', 3)], avgs[('assumed (spec)', 4)]
    print('   assumed mix: %.2f intel after 3 houses, %.2f after 4 (aim 1.5-2.5); unspent pays $%d each' % (
        lo, hi, INTEL['INTEL_CASH']))
    check(1.5 <= lo <= 2.5 and 1.5 <= hi <= 2.5, 'intel pacing %.2f / %.2f outside 1.5-2.5' % (lo, hi))
    print('   cards: Floor plan %d, Inside man %d, Fence on standby %d: with 2 intel one big card or the plan '
          '+ $%d; 3 buys a big card and the plan' % (INTEL['INTEL_COST_PLAN'], INTEL['INTEL_COST_INSIDER'],
                                                    INTEL['INTEL_COST_FENCE'], INTEL['INTEL_CASH']))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--step', type=int, default=4)
    a = ap.parse_args()
    table_ladder()
    table_unlock()
    table_escape(a.step)
    table_insider()
    table_intel()
    if FAILS:
        print('FAILED: %d check(s)' % len(FAILS))
        sys.exit(1)
    print('OK: every notoriety check passed')


if __name__ == '__main__':
    main()
