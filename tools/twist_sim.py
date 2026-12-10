"""Boons and banes (0.7): checks the house twists' numbers without GameMaker.

    python3 tools/twist_sim.py            # all tables and checks; exit code 1 if a check fails
    python3 tools/twist_sim.py --maps N   # roll N maps for the last table (default 20000)

What it mirrors (keep it in step with the GML):
  * map_mods_of / house_mod_is / the legacy global.house_mod (scr_map): "" / "big" / ["key", "bolts"].
  * The bane payout in house_rate (scr_score): with a bane twist and at least TWIST_BANE_RANK badges
    (rank B or better) the house pays round(cash x TWIST_BANE_CASH) more and TWIST_BANE_REP more REP.
  * security_alarm_time (scr_security): ALARM_TIME, or TWIST_TRIGGER_ALARM with the Hair trigger;
    at notoriety N3+ NOTORIETY_ALARM_CUT / NOTORIETY_TRIGGER_CUT less, and in the mansion never
    below NOTORIETY_ALARM_FLOOR at any level (tools/notoriety_sim.py works the floor out).
  * camera_see_rate (scr_security): (0.005 + 0.025 x close) x (0.6 + 0.4 x light) per step,
    x TWIST_TRIGGER_SEE with the Hair trigger. The eye meter is full at 1 (60 steps a second).
  * map_roll_double's empty-bane rule: key + bolts only where a locked door is left after the key
    (render_map.LOCKED_DOORS, checked against the room files).
  * map_roll_mods, through tools/render_map.py's port (same rules, Python random numbers):
    the expected extra cash per bane house, with each house's full loot (from the room files),
    at notoriety 0 and (0.8) at N1+ (map_twist_chance 0.75, map_double_col 2) and N5 (the
    mansion always has the Hair trigger).
No third-party packages: only the standard library and the tools in this folder.
"""
import os, sys, re, argparse
TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
P = os.path.dirname(TOOLS)

FAILS = []


def check(ok, what):
    if not ok:
        FAILS.append(what)
        print('   FAIL ' + what)


def gml_macro(script, name):
    """The number of a #macro in scripts/<script>/<script>.gml."""
    txt = open(os.path.join(P, 'scripts', script, script + '.gml')).read()
    m = re.search(r'#macro\s+' + name + r'\s+([0-9.]+)', txt)
    assert m, 'macro %s not found in %s' % (name, script)
    v = float(m.group(1))
    return int(v) if v == int(v) else v


TWIST_BANE_CASH = gml_macro('scr_map', 'TWIST_BANE_CASH')
TWIST_BANE_REP = gml_macro('scr_map', 'TWIST_BANE_REP')
TWIST_BANE_RANK = gml_macro('scr_map', 'TWIST_BANE_RANK')
TWIST_TRIGGER_ALARM = gml_macro('scr_map', 'TWIST_TRIGGER_ALARM')
BIGFISH_REP = gml_macro('scr_map', 'BIGFISH_REP')
BIGFISH_CARDS = gml_macro('scr_map', 'BIGFISH_CARDS')
TWIST_TRIGGER_SEE = gml_macro('scr_map', 'TWIST_TRIGGER_SEE')
ALARM_TIME = gml_macro('scr_security', 'ALARM_TIME')
NOTORIETY_ALARM_CUT = gml_macro('scr_run', 'NOTORIETY_ALARM_CUT')
NOTORIETY_TRIGGER_CUT = gml_macro('scr_run', 'NOTORIETY_TRIGGER_CUT')
NOTORIETY_ALARM_FLOOR = gml_macro('scr_run', 'NOTORIETY_ALARM_FLOOR')
NOTORIETY_TWIST_CHANCE = gml_macro('scr_run', 'NOTORIETY_TWIST_CHANCE')
NOTORIETY_DOUBLE_COL = gml_macro('scr_run', 'NOTORIETY_DOUBLE_COL')
BOONS = ['power', 'big', 'key']
BANES = ['light', 'trigger', 'bolts']
RANKS = ['D', 'C', 'B', 'A', 'S']           # by number of badges (house_rate)


# ------------------------------------------------------------------ ports of the GML

def map_mods_of(v):
    """'' -> [], 'big' -> ['big'], a list -> a copy."""
    if isinstance(v, list):
        return list(v)
    if isinstance(v, str) and v != '':
        return [v]
    return []


def house_mod_start(next_value, style25=True):
    """Returns (global.house_mods, global.house_mod) after house_mod_start."""
    mods = map_mods_of(next_value) if style25 else []
    return mods, (mods[0] if mods else '')


def house_mod_is(mods, m):
    return m in mods


def map_mods_bane(mods):
    return any(t in BANES for t in mods)


def bane_payout(mods, badges, cash):
    """house_rate's bane part: (bane, bane_bonus, bane_rep)."""
    bane = map_mods_bane(mods)
    if bane and badges >= TWIST_BANE_RANK:
        return bane, round(cash * TWIST_BANE_CASH), TWIST_BANE_REP
    return bane, 0, 0


def big_fish_payout(mods, badges, cash):
    """house_rate for the Big Fish (1.0): the bane part, + BIGFISH_REP at rank B or better
    (big_rep), and perk_offer_count's cards: BIGFISH_CARDS at rank C or better.
    Returns (bane_bonus, bane_rep + big_rep, cards)."""
    _, bonus, rep = bane_payout(mods, badges, cash)
    big_rep = BIGFISH_REP if badges >= TWIST_BANE_RANK else 0
    cards = BIGFISH_CARDS if badges >= 1 else 0
    return bonus, rep + big_rep, cards


def security_alarm_time(mods, notoriety=0, room=''):
    trigger = house_mod_is(mods, 'trigger')
    t = TWIST_TRIGGER_ALARM if trigger else ALARM_TIME
    if notoriety >= 3:
        t -= NOTORIETY_TRIGGER_CUT if trigger else NOTORIETY_ALARM_CUT
    if room == 'h_mansion':                  # notoriety_alarm_time: the floor holds at every level
        t = max(t, NOTORIETY_ALARM_FLOOR)
    return t


def camera_see_rate(close, light, mods):
    rate = 0.005 + 0.025 * close
    rate *= 0.6 + 0.4 * light
    if house_mod_is(mods, 'trigger'):
        rate *= TWIST_TRIGGER_SEE
    return rate


# ------------------------------------------------------------------ the tables

def table_mods():
    print('== map_mods_of / house_mod_is / legacy global.house_mod')
    for v in ('', 'big', ['key', 'bolts']):
        mods, legacy = house_mod_start(v)
        print('   house_mod_next %-18r -> house_mods %-18r house_mod %-7r is(big) %-5s is(bolts) %-5s bane %s' % (
            v, mods, legacy, house_mod_is(mods, 'big'), house_mod_is(mods, 'bolts'), map_mods_bane(mods)))
    check(house_mod_start('')[0] == [] and house_mod_start('')[1] == '', '"" must give no twist')
    check(house_mod_start('big') == (['big'], 'big'), '"big" must give ["big"]')
    check(house_mod_start(['key', 'bolts']) == (['key', 'bolts'], 'key'), '["key","bolts"]: list + legacy "key"')
    check(house_mod_start(['big'], style25=False) == ([], ''), 'flat rooms have no twist')
    src = ['key', 'bolts']
    copy = map_mods_of(src); copy.append('x')
    check(src == ['key', 'bolts'], 'map_mods_of must copy the array')


def table_payout():
    print('== Bane payout (house_rate): extra cash / REP, by rank and house cash')
    print('   rank badges | cash 0      | cash 1000   | cash 4000   | no bane, cash 4000')
    for badges in range(4, -1, -1):
        cells = []
        for cash in (0, 1000, 4000):
            bane, bonus, rep = bane_payout(['light'], badges, cash)
            cells.append('+$%-5d +%d' % (bonus, rep))
            if badges < TWIST_BANE_RANK or cash == 0:
                check(bonus == 0, 'no bonus below rank B or with cash 0 (rank %s, cash %d)' % (RANKS[badges], cash))
            if badges < TWIST_BANE_RANK:
                check(rep == 0, 'no REP below rank B (rank %s)' % RANKS[badges])
            else:
                check(bonus == round(TWIST_BANE_CASH * cash), 'payout must be round(0.3 x cash)')
                check(rep == TWIST_BANE_REP, 'bane REP at rank B+')
        _, nb, nr = bane_payout(['big'], badges, 4000)
        check(nb == 0 and nr == 0, 'a boon pays nothing extra')
        print('   %s    %d      | %s | %s | %s | +$%d +%d' % (RANKS[badges], badges, cells[0], cells[1], cells[2], nb, nr))
    _, b2, r2 = bane_payout(['key', 'bolts'], 3, 1000)
    check(b2 == 300 and r2 == 1, 'a double (boon + bane) pays like one bane')
    print('== Big Fish payout (house_rate + perk_offer_count): a double, cash 1000')
    for badges in range(4, -1, -1):
        bonus, rep, cards = big_fish_payout(['key', 'bolts'], badges, 1000)
        print('   %s    %d      | +$%-4d +%d REP, %d Crew Kit cards' % (RANKS[badges], badges, bonus, rep, cards))
        if badges >= TWIST_BANE_RANK:
            check(rep == TWIST_BANE_REP + BIGFISH_REP and bonus == 300, 'big fish at rank B+: bane pay + 2 REP')
        else:
            check(rep == 0 and bonus == 0, 'big fish below rank B: no extra cash or REP')
        check(cards == (BIGFISH_CARDS if badges >= 1 else 0), 'big fish cards: 3 at rank C+, 0 at D')


def table_alarm():
    print('== security_alarm_time')
    a0, a1 = security_alarm_time([]), security_alarm_time(['trigger'])
    print('   no twist: %s s    Hair trigger: %s s    (Deadbolts + Hair trigger never roll: two banes)' % (a0, a1))
    check(a0 == 10 and a1 == 6, 'alarm time must be 10 / 6')
    print('   notoriety | house: no twist / Hair trigger | mansion (N5: always the trigger)')
    for n in range(6):
        h0, h1 = security_alarm_time([], n, 'h_townhouse'), security_alarm_time(['trigger'], n, 'h_townhouse')
        mm = ['trigger'] if n >= 5 else []
        m = security_alarm_time(mm, n, 'h_mansion')
        print('   N%d        | %2d s / %2d s                   | %2d s (floor)' % (n, h0, h1, m))
        if n < 3:
            check((h0, h1) == (10, 6), 'N%d: alarm must be 10 / 6' % n)
        else:
            check((h0, h1) == (8, 5), 'N%d: alarm must be 8 / 5' % n)
        check(m == NOTORIETY_ALARM_FLOOR, 'N%d: mansion alarm must be the floor at every level' % n)
        if n > 0:
            prev = security_alarm_time(['trigger'] if n - 1 >= 5 else [], n - 1, 'h_mansion')
            check(m <= prev, 'N%d: the mansion alarm must not grow with the level' % n)


def table_camera():
    print('== Hair trigger: seconds for one camera to fill an empty eye meter (camera_see_rate)')
    print('   light   close | normal  | Hair trigger x%s' % TWIST_TRIGGER_SEE)
    for light in (0.283, 0.585):
        for close in (0.1, 0.5, 0.9):
            t0 = 1 / (camera_see_rate(close, light, []) * 60)
            t1 = 1 / (camera_see_rate(close, light, ['trigger']) * 60)
            print('   %.3f   %.1f   | %5.2f s | %5.2f s' % (light, close, t0, t1))
            check(abs(t0 / t1 - TWIST_TRIGGER_SEE) < 1e-9, 'the trigger must be exactly x1.25 faster')


def room_locked_doors(room):
    """How many o_door25 in the room start locked (the room file's `locked` property)."""
    from gmyy import _loadyy
    y = _loadyy(os.path.join(P, 'rooms', room, room + '.yy'))
    n = 0
    for L in y['layers']:
        for i in L.get('instances', []) or []:
            if i['objectId']['name'] != 'o_door25':
                continue
            pr = {p['propertyId']['name']: p['value'] for p in i.get('properties', [])}
            n += 1 if str(pr.get('locked', 'False')) == 'True' else 0
    return n


# The one-lock houses: map_roll_double skips "bolts" after "key" there
# (`_room == h_cottage || _room == h_bungalow` in scr_map.gml).
ONE_LOCK_HOUSES = {'h_cottage', 'h_bungalow'}


def table_bolts():
    import render_map as rm
    print('== Deadbolts after the Spare key: locked doors left to bolt (house_mod_start: key, then bolts)')
    for r in rm.TWIST_ROOMS:
        n = room_locked_doors(r)
        left = n - 1
        allowed = left > 0
        print('   %-12s %d locked door(s) -> %d left after the key: key + bolts double %s' % (
            r, n, left, 'allowed' if allowed else 'never rolled (map_roll_double skips bolts)'))
        check(rm.LOCKED_DOORS[r] == n, 'render_map.LOCKED_DOORS[%s] = %d, room has %d' % (r, rm.LOCKED_DOORS[r], n))
        check(allowed == (r not in ONE_LOCK_HOUSES), 'map_roll_double must skip bolts after key exactly in one-lock houses (%s)' % r)
        check((r in rm.ONE_LOCK_HOUSES) == (r in ONE_LOCK_HOUSES), 'render_map.ONE_LOCK_HOUSES differs (%s)' % r)
    # The route only puts the cottage in column 1 (no doubles there), so rolled maps never test the
    # rule: roll 4000 doubles straight through render_map.roll_mods for a cottage / townhouse in column 3.
    import random
    rnd = random.Random(7)
    for r in rm.TWIST_ROOMS:
        nodes = [dict(kind='house', room=r, col=rm.TWIST_DOUBLE_COL, mod='') for _ in range(4000)]
        rm.roll_mods(nodes, rnd)
        doubles = [n['mod'] for n in nodes if len(rm.mods_of(n['mod'])) == 2]
        kb = sum(1 for m in doubles if m == ['key', 'bolts'])
        print('   %-12s column %d: %d doubles, %d of them key + bolts' % (r, rm.TWIST_DOUBLE_COL, len(doubles), kb))
        check(doubles, 'no doubles rolled for %s' % r)
        if rm.LOCKED_DOORS[r] < 2:
            check(kb == 0, 'key + bolts rolled in %s' % r)


def room_loot(room):
    """All the loot of a house: o_item and o_safe item_value (defaults 100 / 1, as in the objects)."""
    from gmyy import _loadyy
    y = _loadyy(os.path.join(P, 'rooms', room, room + '.yy'))
    total = 0
    for L in y['layers']:
        for i in L.get('instances', []) or []:
            o = i['objectId']['name']
            if o not in ('o_item', 'o_safe'):
                continue
            pr = {p['propertyId']['name']: p['value'] for p in i.get('properties', [])}
            total += int(float(pr.get('item_value', 100 if o == 'o_item' else 1)))
    return total


def table_maps(count, notoriety=0):
    import render_map as rm
    rules = rm.Rules(notoriety=notoriety)
    check(rm.NOTORIETY_TWIST_CHANCE == NOTORIETY_TWIST_CHANCE and rm.NOTORIETY_DOUBLE_COL == NOTORIETY_DOUBLE_COL,
          'render_map.py notoriety numbers must match scr_run')
    print('== %d rolled maps at N%d (render_map.py port of map_roll_mods): extra cash per bane house' % (count, notoriety))
    loot = {r: room_loot(r) for r in rm.TWIST_ROOMS}
    print('   full loot per house: ' + ', '.join('%s $%d' % (r, v) for r, v in loot.items()))
    bane_houses = 0; extra = 0; twisted = 0; houses = 0; fish = 0; per_room = {r: [0, 0] for r in rm.TWIST_ROOMS}
    for s in range(count):
        m, _ = rm.build(100000 + s, rules)
        boss = map_mods_of(m[-1]['mod'])
        check(boss == (['trigger'] if notoriety >= 5 else []), 'N%d mansion twist %s' % (notoriety, boss))
        for n in m:
            if n['kind'] != 'house' or n['room'] not in rm.TWIST_ROOMS:
                continue
            mods = map_mods_of(n['mod'])
            if not n.get('big_fish'):          # the Big Fish's double is map_roll_big_fish's
                houses += 1
                twisted += 1 if mods else 0
            else:
                fish += 1
            check(sum(1 for t in mods if t in BANES) <= 1, 'never two banes (%s)' % mods)
            check(sum(1 for t in mods if t in BOONS) <= 1, 'never two boons (%s)' % mods)
            check(not ('key' in mods and 'bolts' in mods) or rm.LOCKED_DOORS[n['room']] >= 2,
                  'key + bolts in %s: no locked door left for the Deadbolts' % n['room'])
            if map_mods_bane(mods):
                cash = loot[n['room']] * (1.5 if 'big' in mods else 1)
                _, bonus, _ = bane_payout(mods, TWIST_BANE_RANK, round(cash))
                bane_houses += 1; extra += bonus
                per_room[n['room']][0] += 1; per_room[n['room']][1] += bonus
        if len(FAILS) > 20:
            break
    print('   %d houses (not the Big Fish), %.1f%% with a twist; %.1f%% bane houses, %.2f bane houses per map '
          '(Big Fish included: %d of them)' % (
        houses, 100 * twisted / houses, 100 * bane_houses / (houses + fish), bane_houses / count, fish))
    check(abs(twisted / houses - rules.chance) < 0.02, 'N%d: twist share %.3f, expected %.2f' % (
        notoriety, twisted / houses, rules.chance))
    print('   at rank B+ with all the loot: +$%.0f per bane house on average, +$%.0f per map' % (
        extra / max(1, bane_houses), extra / count))
    for r, (k, e) in per_room.items():
        print('     %-12s %6d bane houses, +$%.0f each' % (r, k, e / max(1, k)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--maps', type=int, default=20000)
    a = ap.parse_args()
    table_mods()
    table_payout()
    table_alarm()
    table_camera()
    table_bolts()
    table_maps(a.maps)
    table_maps(a.maps // 4, 1)
    table_maps(a.maps // 4, 5)
    if FAILS:
        print('FAILED: %d check(s)' % len(FAILS))
        sys.exit(1)
    print('OK: every twist check passed')


if __name__ == '__main__':
    main()
