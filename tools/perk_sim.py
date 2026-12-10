"""perk_sim.py - checks the Crew Kit (run-only perks, scripts/scr_run) on paper.

    python3 tools/perk_sim.py [--runs 20000]

No GameMaker here, so this ports the GML by hand (keep it in step when they change):
  - perk_list, perk_offer_count, perk_candidates, perk_roll_offer, perk_take   (scripts/scr_run)
  - stealth_see_rate_at / stealth_spot_seconds, with the Night Eyes factor   (scripts/scr_stealth)

It checks that:
  1. a full pool gives S/A 3 cards, B/C 2, D 0;
  2. an offer never holds a duplicate or an owned perk, and at most 1 stealth card;
  3. no stealth card is offered once PERK_STEALTH_MAX stealth perks are owned;
  4. Fence Friend is never offered at a fence cut of 1.0;
  5. an exhausted pool gives fewer cards (or none) and never crashes;
  5b. the Big Fish (1.0): S/A/B/C 3 cards (BIGFISH_CARDS; fewer only when the pool runs dry),
     D 0, still at most 1 stealth card;
  6. 20000 random runs (4 houses before the mansion, ranks drawn S..D, a random card taken or a
     skip) never own more than PERK_STEALTH_MAX stealth perks;
  7. the balance guard: no single perk lowers the eye meter gained per pixel crossed by more
     than 20%, no allowed combination by more than 30% (sneaking as the baseline).
It prints how often each perk is offered and the balance table (PLAYTEST.md section 10).
No dependencies. Exit code 1 on any failure.
"""
import random
import sys

FPS = 60
MOVE_SPEED = 3               # o_player in a 2.5D room (style25_player_setup), px per frame
STEALTH_SNEAK_SEE = 0.35
STEALTH_VIEW_RANGE = 300
LIGHT_BAND_DARK = 0.22
DARK_LIGHT = 0.177           # outside on the snow (PLAYTEST.md section 8)
DIM_LIGHT = 0.283            # an unlit indoor floor

# scr_run macros
PERK_STEALTH_MAX = 2
PERK_SNEAK_SPEED = 0.6
PERK_DARK_SEE = 0.85
PERK_PICKS = 2
PERK_CUT = 0.05
BIGFISH_CARDS = 3            # scr_map: Crew Kit cards the Big Fish offers at rank C or better
SINGLE_LIMIT = 0.20          # the most one perk may lower meter-per-pixel
COMBO_LIMIT = 0.30           # the most an allowed combination may lower it

PERKS = [  # key, stealth  (perk_list)
    ('SOL', True), ('EYE', True), ('RUB', False), ('PKT', False), ('EAR', False),
    ('STD', False), ('WID', False), ('ROL', False), ('FEN', False), ('FUS', False),
]
STEALTH = {k for k, s in PERKS if s}
RANKS = ['S', 'A', 'B', 'C', 'D']

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print('FAIL:', what)


# ------------------------------------------------------------------ scr_run copies

def offer_count(rank, big_fish=False):
    """perk_offer_count: the Big Fish offers BIGFISH_CARDS at rank C or better."""
    if big_fish and rank in ('S', 'A', 'B', 'C'):
        return BIGFISH_CARDS
    return {'S': 3, 'A': 3, 'B': 2, 'C': 2}.get(rank, 0)


def candidates(owned, cut):
    stealth_full = sum(1 for k in owned if k in STEALTH) >= PERK_STEALTH_MAX
    out = []
    for k, s in PERKS:
        if k in owned:
            continue
        if k == 'FEN' and cut >= 0.999:
            continue
        if s and stealth_full:
            continue
        out.append(k)
    return out


def roll_offer(rank, owned, cut, rng, big_fish=False):
    """perk_roll_offer: Fisher-Yates with irandom(i) (0..i inclusive), at most 1 stealth card."""
    count = offer_count(rank, big_fish)
    offer = []
    if count <= 0:
        return offer
    c = candidates(owned, cut)
    for i in range(len(c) - 1, 0, -1):
        j = rng.randint(0, i)
        c[i], c[j] = c[j], c[i]
    has_stealth = False
    for k in c:
        if len(offer) >= count:
            break
        if k in STEALTH:
            if has_stealth:
                continue
            has_stealth = True
        offer.append(k)
    return offer


def take(run, key):
    run['perks'].append(key)
    if key == 'ROL':
        run['picks'] += PERK_PICKS
    if key == 'FEN':
        run['cut'] = min(1.0, run['cut'] + PERK_CUT)


def offer_ok(offer, owned, cut, where):
    check(len(set(offer)) == len(offer), f'{where}: duplicate card {offer}')
    check(not any(k in owned for k in offer), f'{where}: owned perk offered {offer} (own {owned})')
    check(sum(1 for k in offer if k in STEALTH) <= 1, f'{where}: two stealth cards {offer}')
    if sum(1 for k in owned if k in STEALTH) >= PERK_STEALTH_MAX:
        check(not any(k in STEALTH for k in offer), f'{where}: stealth card over the cap {offer}')
    if cut >= 0.999:
        check('FEN' not in offer, f'{where}: FEN at cut {cut}')


# ------------------------------------------------------------------ checks

def check_offers(rng):
    # 1. Card count per rank with a full pool
    for rank in RANKS:
        for _ in range(500):
            o = roll_offer(rank, [], 0.8, rng)
            check(len(o) == offer_count(rank), f'rank {rank}: {len(o)} cards, want {offer_count(rank)}')
            offer_ok(o, [], 0.8, f'full pool rank {rank}')
    # 3. Stealth cap reached
    for _ in range(2000):
        o = roll_offer('S', ['SOL', 'EYE'], 0.8, rng)
        offer_ok(o, ['SOL', 'EYE'], 0.8, 'stealth cap')
    # 4. FEN at cut 1.0
    for _ in range(2000):
        o = roll_offer('S', [], 1.0, rng)
        offer_ok(o, [], 1.0, 'cut 1.0')
    # 5. Exhausted pools
    all_keys = [k for k, _ in PERKS]
    for left in range(0, 4):
        owned = all_keys[:len(all_keys) - left]
        for _ in range(200):
            o = roll_offer('S', owned, 0.8, rng)
            offer_ok(o, owned, 0.8, f'pool of {left}')
            check(len(o) <= left, f'pool of {left}: {len(o)} cards')
    o = roll_offer('S', all_keys, 0.8, rng)
    check(o == [], 'empty pool must give no cards')
    # 5b. The Big Fish: 3 cards at S/A/B/C, 0 at D; fewer only when the pool runs dry
    for rank in RANKS:
        want = BIGFISH_CARDS if rank != 'D' else 0
        for _ in range(500):
            o = roll_offer(rank, [], 0.8, rng, big_fish=True)
            check(len(o) == want, f'big fish rank {rank}: {len(o)} cards, want {want}')
            offer_ok(o, [], 0.8, f'big fish rank {rank}')
        for _ in range(500):   # stealth cap reached, FEN gone: still 3 from the 7 left
            o = roll_offer(rank, ['SOL', 'EYE'], 1.0, rng, big_fish=True)
            check(len(o) == want, f'big fish rank {rank}, capped pool: {len(o)} cards')
            offer_ok(o, ['SOL', 'EYE'], 1.0, f'big fish rank {rank}, capped pool')
    for left in range(0, 4):
        owned = all_keys[:len(all_keys) - left]
        for _ in range(200):
            o = roll_offer('C', owned, 0.8, rng, big_fish=True)
            offer_ok(o, owned, 0.8, f'big fish, pool of {left}')
            # the last 3 perks are not stealth perks: the dry pool gives all it has, up to 3
            check(len(o) == min(left, BIGFISH_CARDS), f'big fish, pool of {left}: {len(o)} cards')
    # Only stealth perks left: one card, not two
    owned = [k for k in all_keys if k not in STEALTH]
    for _ in range(200):
        o = roll_offer('A', owned, 0.8, rng)
        check(len(o) == 1 and o[0] in STEALTH, f'only stealth left: {o}')


def check_runs(rng, n_runs):
    offered = {k: 0 for k, _ in PERKS}
    owned_count = {k: 0 for k, _ in PERKS}
    drafts = 0
    max_stealth = 0
    max_owned = 0
    for _ in range(n_runs):
        run = {'perks': [], 'picks': 3, 'cut': rng.choice([0.8, 0.85, 0.9, 0.95, 1.0])}
        for _house in range(4):   # 4 houses before the mansion (the mansion never offers)
            rank = rng.choice(RANKS)
            o = roll_offer(rank, run['perks'], run['cut'], rng)
            offer_ok(o, run['perks'], run['cut'], 'random run')
            if not o:
                continue
            drafts += 1
            for k in o:
                offered[k] += 1
            if rng.random() < 0.9:   # take a random card, or skip
                take(run, rng.choice(o))
            check(run['cut'] <= 1.0 + 1e-9, f'cut over 1: {run["cut"]}')
        st = sum(1 for k in run['perks'] if k in STEALTH)
        max_stealth = max(max_stealth, st)
        max_owned = max(max_owned, len(run['perks']))
        for k in run['perks']:
            owned_count[k] += 1
    check(max_stealth <= PERK_STEALTH_MAX, f'a run owned {max_stealth} stealth perks')
    print(f'== {n_runs} random runs: {drafts} drafts, most perks owned {max_owned}, '
          f'most stealth perks owned {max_stealth} (cap {PERK_STEALTH_MAX})')
    total = sum(offered.values())
    print('   perk  stealth  offered (share of cards)  owned at the mansion (share of runs)')
    for k, s in PERKS:
        print(f'   {k}   {"yes" if s else "   "}      {offered[k] / max(1, total) * 100:5.1f}%'
              f'                    {owned_count[k] / n_runs * 100:5.1f}%')


# ------------------------------------------------------------------ balance (section 6)

def see_rate_at(close, light, sneak, eye=False):
    """stealth_see_rate_at (scr_stealth) with the Night Eyes factor."""
    rate = (0.005 + 0.025 * close) * (0.35 + 0.65 * light)
    if sneak:
        rate *= STEALTH_SNEAK_SEE
    if eye and light < LIGHT_BAND_DARK:
        rate *= PERK_DARK_SEE
    return rate


def spot_seconds(rate):
    return 1 / (rate * FPS) if rate > 0 else 0


def check_balance():
    close = 1 - 150 / STEALTH_VIEW_RANGE   # 150 px away
    cases = [  # name, sneak, speed share, eye
        ('walk', False, 1.0, False),
        ('sneak', True, 0.5, False),
        ('sneak + SOL', True, PERK_SNEAK_SPEED, False),
        ('sneak + EYE', True, 0.5, True),
        ('sneak + SOL + EYE', True, PERK_SNEAK_SPEED, True),
    ]
    print('== balance: eye meter per pixel crossed (x1000) and seconds to spot at 150 px')
    print('   | Move | DARK 0.177: meter/px | vs walk | vs sneak | s to spot | DIM 0.283: meter/px | vs walk | vs sneak | s to spot |')
    print('   |---|---|---|---|---|---|---|---|---|')
    rows = {}
    for name, sneak, share, eye in cases:
        cells = []
        for light in (DARK_LIGHT, DIM_LIGHT):
            rate = see_rate_at(close, light, sneak, eye)
            mpp = rate / (MOVE_SPEED * share)
            cells.append((mpp, spot_seconds(rate)))
        rows[name] = cells
    for name, *_ in cases:
        line = f'   | {name} |'
        for li in range(2):
            mpp, secs = rows[name][li]
            walk = rows['walk'][li][0]
            base = rows['sneak'][li][0]
            line += f' {mpp * 1000:.3f} | {mpp / walk:.2f} | {(mpp / base - 1) * 100:+.0f}% | {secs:.1f} s |'
        print(line)
    # The guard: against plain sneaking, in both bands
    for li, band in enumerate(('DARK', 'DIM')):
        base = rows['sneak'][li][0]
        for name, limit in (('sneak + SOL', SINGLE_LIMIT), ('sneak + EYE', SINGLE_LIMIT),
                            ('sneak + SOL + EYE', COMBO_LIMIT)):
            drop = 1 - rows[name][li][0] / base
            check(drop <= limit + 1e-9, f'{band} {name}: meter per pixel down {drop * 100:.1f}% (limit {limit * 100:.0f}%)')
            print(f'   {band:4} {name:18} -{drop * 100:4.1f}% (limit {limit * 100:.0f}%)')


if __name__ == '__main__':
    args = sys.argv[1:]
    n = 20000
    if '--runs' in args:
        k = args.index('--runs')
        n = int(args[k + 1])
    rng = random.Random(7)
    check_offers(rng)
    print('== offers: card counts S/A 3, B/C 2, D 0; no duplicates, no owned perk, at most 1 stealth card,'
          ' no stealth over the cap, no FEN at cut 1.0, exhausted pools give fewer cards')
    print('== big fish offers: S/A/B/C %d cards, D 0 (fewer only from a dry pool), at most 1 stealth card'
          % BIGFISH_CARDS)
    check_runs(rng, n)
    check_balance()
    print('OK' if not failures else f'PROBLEMS ({len(failures)})')
    sys.exit(0 if not failures else 1)
