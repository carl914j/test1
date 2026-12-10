"""bust_sim.py - checks the numbers of the BUSTED debrief and the next-unlock bar on paper.

No GameMaker here, so this ports the GML by hand (keep it in step when they change):
  - stealth_see_rate_at / stealth_spot_seconds   (scripts/scr_stealth)
  - the seconds and the "what if" of bust_debrief_lines / bust_better_line   (scripts/scr_game)
  - hideout_upgrades / hideout_next_unlock   (scripts/scr_hideout)

It checks that:
  1. every seconds cell of the table in PLAYTEST.md section 8 (the "now" values) comes out
     within 0.05 s (150 px = close 0.5, 270 px = close 0.1, 30 px = close 0.9);
  2. the "what if" line is never slower to spot you than what really happened;
  3. hideout_next_unlock gives the expected text for a few stash / reputation cases.

Run: python3 tools/bust_sim.py   (no dependencies). Prints OK or stops at the first failure.
"""

FPS = 60
STEALTH_SNEAK_SEE = 0.35
UNLIT_LIGHT = 0.283          # an indoor floor with no lamp (bust_better_line)
HIDEOUT_REP_PER_LEVEL = 4


# ------------------------------------------------------------------ scr_stealth

def see_rate_at(close, light, sneak):
    rate = (0.005 + 0.025 * close) * (0.35 + 0.65 * light)
    if sneak:
        rate *= STEALTH_SNEAK_SEE
    return rate


def spot_seconds(rate):
    if rate <= 0:
        return 0
    return 1 / (rate * FPS)


# ------------------------------------------------------------------ scr_game (numbers only)

def better(close, light, sneak):
    """bust_better_line: (text kind, seconds) of the best what-if, or (None, actual seconds)."""
    best, best_s = None, spot_seconds(see_rate_at(close, light, sneak))
    if not sneak:
        here = spot_seconds(see_rate_at(close, light, True))
        if here > best_s:
            best, best_s = 'here', here
    if light >= 0.35:
        dark = spot_seconds(see_rate_at(close, UNLIT_LIGHT, True))
        if dark > best_s:
            best, best_s = 'unlit', dark
    return best, best_s


def secs_text(s):
    """string_format(s, 1, 1)"""
    return '%.1f' % s


# ------------------------------------------------------------------ scr_hideout

UPGRADES = [
    {'name': 'Extra lockpick at the start', 'key': 'up_picks', 'price': 200, 'most': 5},
    {'name': 'Wider lockpick sweet spot',   'key': 'up_zone',  'price': 300, 'most': 5},
    {'name': 'Better fence cut',            'key': 'up_cut',   'price': 500, 'most': 4},
]


def money(v):
    return '${:,}'.format(round(v))


def next_unlock(save):
    buy = gate = None
    for up in UPGRADES:
        level = save[up['key']]
        if level >= up['most']:
            continue
        cost = up['price'] * (level + 1)
        need_rep = HIDEOUT_REP_PER_LEVEL * level
        if save['rep'] >= need_rep:
            if buy is None or cost < buy[1]:
                buy = (up, cost, level)
        elif gate is None or need_rep < gate[1]:
            gate = (up, need_rep, level)
    if buy:
        up, cost, level = buy
        name = '%s (%d)' % (up['name'], level + 1)
        if save['stash'] >= cost:
            return {'text': 'Ready to buy: ' + name, 'have': 1, 'need': 1}
        return {'text': money(cost - save['stash']) + ' more for ' + name, 'have': save['stash'], 'need': cost}
    if gate:
        up, need_rep, level = gate
        return {'text': 'Rep %d/%d: %s unlocks' % (save['rep'], need_rep, up['name']), 'have': save['rep'], 'need': need_rep}
    return None


# ------------------------------------------------------------------ checks

# PLAYTEST.md section 8, the "now" numbers: light, 150 px walking, 270 px, 30 px, 150 px sneaking
TABLE = [
    ('Dark corridor',        0.283, 1.78, 4.2, 1.14, 5.1),
    ('Outside on the snow',  0.177, 2.05, 4.8, 1.30, 5.9),
    ('Typical lit room',     0.436, 1.50, 3.5, 0.96, 4.3),
    ('Brightest tenth',      0.585, 1.30, 3.0, 0.83, 3.7),
    ("A floor lamp's foot",  0.800, 1.09, 2.6, 0.70, 3.1),
    ('Power cut, indoors',   0.170, 2.07, 4.8, 1.32, 5.9),
]


def main():
    # 1. the table
    for name, light, walk150, walk270, walk30, sneak150 in TABLE:
        cells = [(0.5, False, walk150), (0.1, False, walk270), (0.9, False, walk30), (0.5, True, sneak150)]
        for close, sneak, want in cells:
            got = spot_seconds(see_rate_at(close, light, sneak))
            assert abs(got - want) <= 0.05, '%s close %.1f sneak %s: %.3f s, table says %.2f s' % (
                name, close, sneak, got, want)
    # The brief's own sanity check
    assert secs_text(spot_seconds(see_rate_at(0.5, 0.283, True))) == '5.1'
    assert abs(spot_seconds(see_rate_at(0.5, 0.283, False)) - 1.78) < 0.005

    # 2. the what-if is never slower to spot you than what happened (finer grid of every case)
    shown = {'here': 0, 'unlit': 0, None: 0}
    for ci in range(0, 101):
        close = ci / 100
        for li in range(0, 101):
            light = li / 100
            for sneak in (False, True):
                actual = spot_seconds(see_rate_at(close, light, sneak))
                kind, secs = better(close, light, sneak)
                assert secs >= actual - 1e-9, 'what-if quicker than reality at %s %s %s' % (close, light, sneak)
                if kind is not None:
                    assert secs > actual
                if not sneak:
                    assert kind is not None, 'walking always has a what-if'
                shown[kind] += 1
    # Two examples written out
    k, s = better(0.5, 0.283, False)
    assert k == 'here' and secs_text(s) == '5.1', (k, s)
    k, s = better(0.5, 0.8, False)
    assert k == 'unlit' and secs_text(s) == '5.1', (k, s)

    # 3. the next unlock
    base = {'stash': 0, 'rep': 0, 'up_picks': 0, 'up_zone': 0, 'up_cut': 0}
    r = next_unlock(dict(base))
    assert r['text'] == '$200 more for Extra lockpick at the start (1)', r
    assert (r['have'], r['need']) == (0, 200)
    r = next_unlock(dict(base, stash=250))
    assert r['text'] == 'Ready to buy: Extra lockpick at the start (1)' and r['have'] == r['need'] == 1, r
    # level 1 of picks bought (next costs 400, needs rep 4): the zone (300, rep 0) is cheaper
    r = next_unlock(dict(base, up_picks=1, stash=120))
    assert r['text'] == '$180 more for Wider lockpick sweet spot (1)', r
    # everything at level 1 and no reputation: all gated, the lowest gate is 4
    r = next_unlock(dict(base, up_picks=1, up_zone=1, up_cut=1, rep=2, stash=9999))
    assert r['text'] == 'Rep 2/4: Extra lockpick at the start unlocks', r
    # rep high enough again: the cheapest level 2
    r = next_unlock(dict(base, up_picks=1, up_zone=1, up_cut=1, rep=4, stash=100))
    assert r['text'] == '$300 more for Extra lockpick at the start (2)', r
    # all maxed
    assert next_unlock(dict(base, up_picks=5, up_zone=5, up_cut=4, rep=99, stash=99999)) is None
    # an old save with more than the top level counts as maxed
    assert next_unlock(dict(base, up_picks=7, up_zone=5, up_cut=4)) is None

    print('OK: PLAYTEST s8 table reproduced (24 cells, +-0.05 s); what-if never slower over %d cases '
          '(sneak here %d, unlit spot %d, none %d); next unlock 7 cases' % (
              sum(shown.values()), shown['here'], shown['unlit'], shown[None]))


if __name__ == '__main__':
    main()
