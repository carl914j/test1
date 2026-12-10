"""Preview and test the route map (o_map + scripts/scr_map) without GameMaker.

It is a Python port of scr_map.gml: the map generator (map_build and the functions it calls)
and the town-map painting (map_paint_* / map_icon_* / the overlays of o_map's Draw GUI).
Python's random numbers are not GameMaker's, so seed 3 here is NOT the map of a GameMaker run
with seed 3 - but every map it makes follows the same rules, so the tests and pictures hold.

    python3 tools/render_map.py --test 2000                  # generate 2000 maps, check the rules
    python3 tools/render_map.py --render 1 2 3 --out DIR     # DIR/map_seed1.png ... (1920x1080)
    python3 tools/render_map.py --json dump.json --out DIR   # draw a map logged by the game
        (o_map's Create logs the map, where you are and the roads walked, each time the map
        opens: save the "MAP JSON: ..." line from GameMaker's Output window into a file)

Options for --render: --at N (stand on node N; default the hideout, 0), --scouted (Town map
bought: every twist shown), --hover N (mouse over node N).

Options for --test and --render (0.8):
  --runs K       global.save.runs = K (default 3: a player past the First Night). --runs 0 is the
                 very first run (column 1 cottages only, no bane in column 1); --first-run = --runs 0.
                 While K < TIP_RUNS (3) at notoriety 0 the GENTLE rules apply (map_gentle_run):
                 every column-2 house is the townhouse or the bungalow (half and half), no penthouse
                 before column 3, no bane in columns 1-2.
  --notoriety N  the run's notoriety level (scr_run): N1+ twist chance 0.75 and doubles from
                 column 2 (map_twist_chance / map_double_col), N5 the mansion gets ['trigger'].
--test also prints the build retries (map_build's tries and map_try_build's kind rolls, per
column count) and how many seeds would need the fixed map.

Twists (map_roll_mods): a node's 'mod' is a list of twist ids, boon first (['big'], ['light'],
['key', 'bolts']); [] (or '' in an old dump) = no twist. --test also prints the share of houses
with a twist, the bane share of single twists and the double share from column 3 on.

Fence Orders (map_roll_orders, 0.8): a node's 'order' is the name of the item the fence wants
('' = none). --test checks they sit only on cottage / bungalow / townhouse / penthouse houses, that every
order item really exists in that room's generator (tools/rooms/<room>.py) and that the Python
table matches map_order_items in scr_map.gml, the share of ordered houses (45-55%) and the
bounties (<= ORDER_MAX). --render draws the gold crate and, with --hover, the ORDER line.

Big Fish (map_roll_big_fish, 1.0): on BIGFISH_CHANCE of the maps one townhouse / penthouse from
column BIGFISH_COL on (one the route can skip: map_big_fish_avoidable) is the Big Fish ('big_fish'
True), with a fresh double twist. Never on the first run or the gentle runs. --test checks those
rules, that a road 0 -> boss skips it, and prints the share of maps with one. --render draws the
gold fish on its label and its "BIG FISH:" line in the --hover panel (--hover-fish: hover the Big Fish). A node's 'rank' (from a
dump, or --ranks i:R,...) draws the trophy-trail rank letter at the end of its label.

The Bungalow (1.1, map_roll_stop): a rolled house is the townhouse (r2 < 0.4), the penthouse
(< 0.8) or the bungalow (BUNGALOW_SHARE, the rest); a gentle column-2 house is the townhouse or the
bungalow. The bungalow gets all 6 twists, is a one-lock house for key + bolts (like the cottage)
and is never the Big Fish. --test prints its share of the house stops (and of gentle column 2),
and map_try_build's success rate (one try within its 100 kind rolls) next to the rate before the
bungalow (BUILD_RATE_BEFORE): it must not drop by more than 2 percentage points.

Keep it in step with scr_map.gml when you change the map there.
"""
import sys, os, re, math, json, random, argparse
TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
P = os.path.dirname(TOOLS)

# ------------------------------------------------------------------ generator (port of map_build)

LANES = [248, 420, 592, 764]        # map_lane_y: the 4 rows nodes stand on (GUI px)
MID_Y = 508                         # start and boss row
EASY = ['tutorial', 'h_cottage']
MIDDLE = ['h_townhouse', 'h_apartment']    # map_kinds_ok: both must be on every map
GENTLE_COL2 = ['h_townhouse', 'h_bungalow']  # map_roll_stop: a gentle column-2 house (choose)
BUNGALOW_SHARE = 0.2                       # map_roll_stop: r2 < 0.4 townhouse, < 0.8 penthouse, else bungalow
BIGFISH_ROOMS = ('h_townhouse', 'h_apartment')   # map_roll_big_fish: never the cottage or the bungalow
FUSE_HOUSES = ['h_bungalow', 'h_townhouse', 'h_apartment', 'h_mansion']

# The house twists (macros at the top of scr_map.gml)
TWIST_CHANCE = 0.55
TWIST_DOUBLE_CHANCE = 0.15
TWIST_DOUBLE_COL = 3
# The Big Fish (BIGFISH_ macros at the top of scr_map.gml)
BIGFISH_CHANCE = 0.6
BIGFISH_COL = 3
BIGFISH_REP = 2
BIGFISH_CARDS = 3
BIGFISH_GOLD = (255, 196, 64)
# map_draw_fish: (x1, y1, x2, y2, colour) in GUI px from the top left of its 16 x 10 box
FISH_BOXES = ((0, 0, 2, 2, BIGFISH_GOLD), (0, 8, 2, 10, BIGFISH_GOLD),      # tail tips
              (2, 2, 4, 4, BIGFISH_GOLD), (2, 6, 4, 8, BIGFISH_GOLD),       # tail fork
              (4, 4, 6, 6, BIGFISH_GOLD),                                   # where the tail joins
              (6, 2, 14, 8, BIGFISH_GOLD), (14, 4, 16, 6, BIGFISH_GOLD),    # body (3 rows), nose
              (10, 2, 12, 4, (28, 18, 21)))                                # the eye (MAP_INK)
BIGFISH_TEXT = '%d-card Crew Kit at rank C+, +%d REP at B+' % (BIGFISH_CARDS, BIGFISH_REP)
# Notoriety (macros at the top of scr_run.gml) and the First Night (TIP_RUNS in scr_game.gml)
NOTORIETY_TWIST_CHANCE = 0.75
NOTORIETY_DOUBLE_COL = 2
TIP_RUNS = 3


class Rules:
    """What the save and the run say when a map is rolled: global.save.runs and notoriety()."""
    def __init__(self, runs=TIP_RUNS, notoriety=0):
        self.runs, self.notoriety = runs, notoriety
        self.first_run = runs == 0                                   # map_roll_kinds / map_roll_mods
        self.gentle = runs < TIP_RUNS and notoriety == 0             # map_gentle_run
        self.chance = NOTORIETY_TWIST_CHANCE if notoriety >= 1 else TWIST_CHANCE        # map_twist_chance
        self.double_col = NOTORIETY_DOUBLE_COL if notoriety >= 1 else TWIST_DOUBLE_COL  # map_double_col


def as_rules(r):
    """Old callers pass first_run (a bool); new ones a Rules."""
    if isinstance(r, Rules):
        return r
    return Rules(runs=0) if r else Rules()
BOONS = ['power', 'big', 'key']
BANES = ['light', 'trigger', 'bolts']
TWIST_ROOMS = ['h_cottage', 'h_bungalow', 'h_townhouse', 'h_apartment']        # map_mod_room_ok
SECURITY_HOUSES = ['h_bungalow', 'h_townhouse', 'h_apartment']                 # a camera or a laser (and a fuse box)
LOCKED_DOOR_HOUSES = ['h_cottage', 'h_bungalow', 'h_townhouse', 'h_apartment']  # a locked o_door25
# Locked o_door25 per house (python3 tools/reach.py <room> --mod bolts counts them). The Spare key
# opens one, so a key + bolts double needs 2 or more, or the Deadbolts bane is empty: map_roll_double
# skips "bolts" after "key" in the one-lock houses (ONE_LOCK_HOUSES: the cottage and the bungalow).
LOCKED_DOORS = {'h_cottage': 1, 'h_bungalow': 1, 'h_townhouse': 2, 'h_apartment': 2}
ONE_LOCK_HOUSES = ('h_cottage', 'h_bungalow')   # map_roll_double's (_room == h_cottage || _room == h_bungalow)

# Fence Orders (ORDER_* macros and map_order_items at the end of scr_map.gml)
ORDER_CHANCE = 0.5
ORDER_MAX = 800
ORDER_REP = 1
# room -> [(name, base value, weight)]: only items the room generators place (checked by --test)
ORDER_ITEMS = {
    'h_cottage': [('Watch', 400, 2), ('Laptop', 600, 1), ('Necklace', 250, 1)],
    'h_bungalow': [('Necklace', 350, 2), ('TV', 300, 1), ('Silverware', 300, 1), ('Jewels', 900, 1)],
    'h_townhouse': [('Necklace', 450, 2), ('Laptop', 700, 1), ('Camera', 250, 1), ('Gold coins', 1800, 1)],
    'h_apartment': [('Watch', 450, 2), ('Necklace', 500, 1), ('Earrings', 250, 1), ('Tablet', 300, 1),
                    ('Cash stash', 2000, 1)],
}


def order_items(room):
    """map_order_items: [(name, value, weight)] for room, [] for any other room."""
    return ORDER_ITEMS.get(room, [])


def order_bounty(room, name):
    """map_order_bounty: the item's base value, at most ORDER_MAX (0 if not an order item)."""
    for n, v, w in order_items(room):
        if n == name:
            return min(ORDER_MAX, v)
    return 0


def roll_orders(nodes, rnd):
    """map_roll_orders: each house with order items gets one with chance ORDER_CHANCE,
    a weighted pick (random(total), subtract weights until below 0)."""
    for n in nodes:
        n['order'] = ''
        if n['kind'] != 'house':
            continue
        items = order_items(n['room'])
        if not items:
            continue
        if rnd.random() >= ORDER_CHANCE:
            continue
        r = rnd.random() * sum(w for _, _, w in items)
        for k, (name, _, w) in enumerate(items):
            r -= w
            if r < 0 or k == len(items) - 1:
                n['order'] = name
                break


def generator_items(room):
    """{item name: value} of every o_item and o_safe the room's generator places, parsed from
    tools/rooms/<room>.py (item('Name', value, ...) and r.add('o_safe', ..., item_name=..., item_value=...))."""
    import re
    path = os.path.join(TOOLS, 'rooms', room + '.py')
    txt = open(path).read()
    out = {}
    for m in re.finditer(r"^\s*item\(\s*'([^']+)'\s*,\s*(\d+)", txt, re.M):
        out[m.group(1)] = int(m.group(2))
    for m in re.finditer(r"r\.add\(\s*'o_safe'[^\n]*item_name\s*=\s*'([^']+)'[^\n]*item_value\s*=\s*(\d+)", txt):
        out[m.group(1)] = int(m.group(2))
    return out


def gml_order_items():
    """map_order_items as written in scr_map.gml: {room: [(name, value, weight)]}."""
    import re
    g = open(os.path.join(P, 'scripts', 'scr_map', 'scr_map.gml')).read()
    body = g[g.index('function map_order_items('):]
    body = body[:body.index('\n}\n')]
    out = {}
    for part in re.split(r'case\s+', body)[1:]:
        room = part.split(':')[0].strip()
        out[room] = [(m.group(1), int(m.group(2)), int(m.group(3))) for m in re.finditer(
            r'name:\s*"([^"]+)",\s*value:\s*(\d+),\s*weight:\s*(\d+)', part)]
    return out


def gml_order_macros():
    """The ORDER_* numbers in scr_map.gml."""
    import re
    g = open(os.path.join(P, 'scripts', 'scr_map', 'scr_map.gml')).read()
    return {m.group(1): float(m.group(2)) for m in re.finditer(r'#macro\s+(ORDER_\w+)\s+([\d.]+)', g)}


def check_order_tables():
    """The order tables must not drift: the Python copy == scr_map.gml, and every item (with its
    base value) is really placed by the room's generator. Raises AssertionError."""
    gm = gml_order_items()
    assert gm == ORDER_ITEMS, 'render_map ORDER_ITEMS != map_order_items in scr_map.gml:\n%s\n%s' % (ORDER_ITEMS, gm)
    mac = gml_order_macros()
    assert mac.get('ORDER_CHANCE') == ORDER_CHANCE and mac.get('ORDER_MAX') == ORDER_MAX \
        and mac.get('ORDER_REP') == ORDER_REP, 'ORDER_* macros differ: %s' % mac
    for room, items in ORDER_ITEMS.items():
        assert room in TWIST_ROOMS, 'order table for %s' % room
        have = generator_items(room)
        for name, value, w in items:
            assert name in have, 'order item %r is not placed by tools/rooms/%s.py' % (name, room)
            assert have[name] == value, 'order item %r: table $%d, generator $%d' % (name, value, have[name])
            assert w >= 1


def check_gml_mirrors():
    """The bungalow's mirrors must not drift from the GML: BUNGALOW_SHARE and the gentle choose in
    map_roll_stop, the one-lock houses in map_roll_double, the "bung" icon look and windows, and
    house_title / house_par in scr_score. Raises AssertionError."""
    import re
    g = open(os.path.join(P, 'scripts', 'scr_map', 'scr_map.gml')).read()
    m = re.search(r'#macro\s+BUNGALOW_SHARE\s+([\d.]+)', g)
    assert m and float(m.group(1)) == BUNGALOW_SHARE, 'BUNGALOW_SHARE differs: %s' % (m and m.group(1))
    stop = g[g.index('function map_roll_stop('):]
    stop = stop[:stop.index('\n}\n')]
    assert 'choose(h_townhouse, h_bungalow)' in stop and '_r2 < 0.4' in stop \
        and '_r2 < 1 - BUNGALOW_SHARE' in stop, 'map_roll_stop differs from roll_stop'
    dbl = g[g.index('function map_roll_double('):]
    dbl = dbl[:dbl.index('\n}\n')]
    one = set(re.findall(r'_room == (h_\w+)', dbl))
    assert one == set(ONE_LOCK_HOUSES), 'map_roll_double one-lock houses %s != %s' % (one, ONE_LOCK_HOUSES)
    look = re.search(r'case "bung":\s*_look = \{ w: (\d+), h: (\d+),\s*roof_h: (\d+),\s*wall: make_color_rgb\((\d+), (\d+), (\d+)\), '
                     r'roof: make_color_rgb\((\d+), (\d+), (\d+)\)', g)
    assert look, 'no "bung" in map_icon_look'
    w, h, rh, wall, rf, wins = ICON['h_bungalow']
    v = [int(x) for x in look.groups()]
    assert (w, h, rh) == tuple(v[:3]) and wall == tuple(v[3:6]) and rf == tuple(v[6:9]), 'bung look %s != %s' % (v, ICON['h_bungalow'])
    assert 'if (_kind == "town" || _kind == "bung") _count = 3;' in g and wins == 3, 'bung windows'
    assert 'if (_node.rm == h_bungalow) return "bung";' in g, 'map_icon_kind: no bung'
    sc = open(os.path.join(P, 'scripts', 'scr_score', 'scr_score.gml')).read()
    assert 'case h_bungalow:  return "The Bungalow";' in sc, 'house_title: no bungalow'
    assert re.search(r'case h_bungalow:\s+return 95;', sc), 'house_par: bungalow is not 95'


def mod_valid(t, room):
    """map_mod_valid: does twist t work in room?"""
    if room not in TWIST_ROOMS:
        return False
    if t in ('power', 'trigger'):
        return room in SECURITY_HOUSES
    if t in ('key', 'bolts'):
        return room in LOCKED_DOOR_HOUSES
    return t in ('big', 'light')


def mods_of(v):
    """map_mods_of: '' -> [], 'big' -> ['big'], a list -> a copy."""
    if isinstance(v, list):
        return list(v)
    if isinstance(v, str) and v != '':
        return [v]
    return []


def col_x(c, last):
    """map_col_x: columns spread from x 160 (start) to 1760 (boss), on whole art pixels."""
    return round((160 + c * 1600 / last) / 4) * 4


def node(x, y, kind, room, col):
    # 'mod' here is node.modifier in GML ('mod' is a GML word)
    return dict(x=x, y=y, kind=kind, room=room, next=[], done=False, mod=[], col=col, order='', big_fish=False,
                rank='')


def pick_lanes(count, rnd):
    """map_pick_lanes: count different lanes, top to bottom."""
    lanes = [0, 1, 2, 3]
    rnd.shuffle(lanes)
    return sorted(lanes[:count])


def link(nodes, a, b, rnd):
    """map_link: join column a to column b with "stars" (one node to two, two to one, or one to
    one) in top-to-bottom order, so roads never cross or touch. False if it can't."""
    na, nb = len(a), len(b)
    if na == 1 or nb == 1:                     # the hideout or the boss: one star for all
        for i in a:
            for j in b:
                nodes[i]['next'].append(j)
        return True
    ia = ib = 0
    last_y = -1
    while ia < na or ib < nb:
        ra, rb = na - ia, nb - ib
        opts = []
        for ta, tb in ((1, 1), (1, 2), (2, 1)):
            if ta > ra or tb > rb:
                continue
            la, lb = ra - ta, rb - tb
            if (la == 0) != (lb == 0):
                continue                         # one column would have nodes left over
            if la > 2 * lb or lb > 2 * la:
                continue                         # the rest could not be paired any more
            ys = [nodes[i]['y'] for i in a[ia:ia + ta]] + [nodes[j]['y'] for j in b[ib:ib + tb]]
            if min(ys) <= last_y:
                continue                         # would touch the star above it
            opts.append((ta, tb, max(ys)))
        if not opts:
            return False
        ta, tb, top = rnd.choice(opts)
        for i in a[ia:ia + ta]:
            for j in b[ib:ib + tb]:
                nodes[i]['next'].append(j)
        ia += ta
        ib += tb
        last_y = top
    return True


def add_column(nodes, prev, c, last, rnd):
    """map_add_column: column c with 2-3 nodes on random lanes, joined to the column before it.
    Lanes that can't be joined without touching roads are tried again (up to 30 times)."""
    for _ in range(30):
        lanes = pick_lanes(rnd.randint(2, 3), rnd)
        first = len(nodes)
        col = []
        for ln in lanes:
            nodes.append(node(col_x(c, last), LANES[ln], '', None, c))
            col.append(len(nodes) - 1)
        if link(nodes, prev, col, rnd):
            return col
        del nodes[first:]                      # take the column away again
        for i in prev:
            nodes[i]['next'] = []
    return None


def roll_kinds(nodes, cols, rnd, first_run=False):
    """map_roll_kinds: column 1 is easy houses, the others a weighted mix.
    first_run (global.save.runs == 0 in the game): column 1 is the cottage only."""
    rules = as_rules(first_run)
    first = cols[1]
    easy = EASY[:]
    rnd.shuffle(easy)
    easy.append(rnd.choice(EASY))          # 2 nodes: one of each; 3: one of them twice
    if rules.first_run:
        easy = ['h_cottage'] * 3
    for k, i in enumerate(first):
        nodes[i]['kind'] = 'house'
        nodes[i]['room'] = easy[k]
    for c in range(2, len(cols) - 1):
        for i in cols[c]:
            for _ in range(10):                # roll again while it repeats the stop before it
                roll_stop(nodes[i], rnd, rules.gentle)
                if not any(same_stop(nodes[p], nodes[i]) for p in cols[c - 1] if i in nodes[p]['next']):
                    break


def roll_stop(n, rnd, gentle=False):
    """map_roll_stop: a house (45%), shop (18%), event (22%) or dice den (15%).
    The house: r2 < 0.4 the townhouse, < 1 - BUNGALOW_SHARE the penthouse, else the bungalow.
    gentle (map_gentle_run): a house in column 2 is the townhouse or the bungalow (choose)."""
    r = rnd.random()
    n['room'] = None
    if r < 0.45:
        n['kind'] = 'house'
        if gentle and n['col'] <= 2:
            n['room'] = rnd.choice(GENTLE_COL2)
        else:
            r2 = rnd.random()
            if r2 < 0.4:
                n['room'] = 'h_townhouse'
            elif r2 < 1 - BUNGALOW_SHARE:
                n['room'] = 'h_apartment'
            else:
                n['room'] = 'h_bungalow'
    elif r < 0.63:
        n['kind'] = 'shop'
    elif r < 0.85:
        n['kind'] = 'event'
    else:
        n['kind'] = 'den'


def same_stop(a, b):
    """map_same_stop: two stops in a row that would feel the same."""
    if a['kind'] != b['kind']:
        return False
    if a['kind'] == 'house':
        return a['room'] == b['room']
    return True


def kinds_ok(nodes):
    """map_kinds_ok: both middle houses on the map, no same stop twice in a row, and on EVERY
    path: a shop, and 3 or 4 houses before the boss."""
    rooms = [n['room'] for n in nodes]
    if 'h_townhouse' not in rooms or 'h_apartment' not in rooms:
        return False
    for n in nodes:
        for j in n['next']:
            if same_stop(n, nodes[j]):
                return False
    cnt = len(nodes)
    lo = [0] * cnt; hi = [0] * cnt; free = [False] * cnt   # free: a path on to the boss with no shop
    for i in range(cnt - 1, -1, -1):
        n = nodes[i]
        h = 1 if n['kind'] == 'house' else 0
        if n['kind'] == 'boss':
            lo[i] = hi[i] = 0; free[i] = True
            continue
        lo[i] = min(lo[j] for j in n['next']) + h
        hi[i] = max(hi[j] for j in n['next']) + h
        free[i] = n['kind'] != 'shop' and any(free[j] for j in n['next'])
    return lo[0] >= 3 and hi[0] <= 4 and not free[0]


def roll_twist(bane, room, skip, rnd):
    """map_roll_twist: a random bane (or boon) that works in room, never skip."""
    ok = [t for t in (BANES if bane else BOONS) if t != skip and mod_valid(t, room)]
    return ok[rnd.randrange(len(ok))]


def roll_mods(nodes, rnd, first_run=False):
    """map_roll_mods: per 2.5D house one roll r: from column 3 r < 0.15 = a double (boon + bane,
    never power + trigger, never key + bolts in a one-lock house); else r < 0.55 = one twist, boon or bane 50/50; first run: no bane in
    column 1. Gentle: no bane in columns 1-2. N1+: chance 0.75, doubles from column 2.
    N5: the mansion gets ['trigger']."""
    rules = as_rules(first_run)
    for n in nodes:
        if n['kind'] == 'boss':
            if rules.notoriety >= 5 and n['room'] == 'h_mansion':
                n['mod'] = ['trigger']
            continue
        if n['kind'] != 'house' or n['room'] not in TWIST_ROOMS:
            continue
        no_bane = (rules.first_run and n['col'] == 1) or (rules.gentle and n['col'] <= 2)
        r = rnd.random()
        if n['col'] >= rules.double_col and r < TWIST_DOUBLE_CHANCE and not no_bane:
            boon = roll_twist(False, n['room'], '', rnd)
            skip = ''
            if boon == 'power':
                skip = 'trigger'
            elif boon == 'key' and n['room'] in ONE_LOCK_HOUSES:
                skip = 'bolts'
            bane = roll_twist(True, n['room'], skip, rnd)
            n['mod'] = [boon, bane]
        elif r < rules.chance:
            bane = rnd.random() < 0.5
            if no_bane:
                bane = False
            n['mod'] = [roll_twist(bane, n['room'], '', rnd)]


def roll_double(room, rnd):
    """map_roll_double: [boon, bane], never power + trigger, never key + bolts in a one-lock house."""
    boon = roll_twist(False, room, '', rnd)
    skip = ''
    if boon == 'power':
        skip = 'trigger'
    elif boon == 'key' and room in ONE_LOCK_HOUSES:
        skip = 'bolts'
    return [boon, roll_twist(True, room, skip, rnd)]


def big_fish_avoidable(nodes, i):
    """map_big_fish_avoidable: is there a road 0 -> boss that does not pass node i?"""
    cnt = len(nodes)
    ok = [False] * cnt
    ok[cnt - 1] = True
    for j in range(cnt - 2, -1, -1):
        ok[j] = j != i and any(ok[k] for k in nodes[j]['next'])
    return ok[0]


def roll_big_fish(nodes, rnd, first_run=False):
    """map_roll_big_fish: none on gentle or first runs; else with BIGFISH_CHANCE one townhouse /
    penthouse from column BIGFISH_COL on that the route can skip gets big_fish and a new double."""
    rules = as_rules(first_run)
    if rules.gentle or rules.first_run:
        return
    if rnd.random() >= BIGFISH_CHANCE:
        return
    cands = [i for i, n in enumerate(nodes) if n['kind'] == 'house' and n['room'] in BIGFISH_ROOMS
             and n['col'] >= BIGFISH_COL and big_fish_avoidable(nodes, i)]
    if not cands:
        return
    n = nodes[cands[rnd.randrange(len(cands))]]
    n['big_fish'] = True
    n['mod'] = roll_double(n['room'], rnd)


def try_build(rnd, first_run=False, stats=None):
    """stats (a dict, optional) counts 'rolls': map_roll_kinds calls, and 'mid': the columns."""
    mid = rnd.randint(5, 6)
    if stats is not None:
        stats['mid'] = mid
    last = mid + 1
    nodes = [node(col_x(0, last), MID_Y, 'start', None, 0)]
    cols = [[0]]
    for c in range(1, mid + 1):
        col = add_column(nodes, cols[c - 1], c, last, rnd)
        if not col:
            return None
        cols.append(col)
    nodes.append(node(col_x(last, last), MID_Y, 'boss', 'h_mansion', last))
    cols.append([len(nodes) - 1])
    link(nodes, cols[mid], cols[last], rnd)
    for _ in range(100):
        roll_kinds(nodes, cols, rnd, first_run)
        if stats is not None:
            stats['rolls'] = stats.get('rolls', 0) + 1
        if kinds_ok(nodes):
            roll_mods(nodes, rnd, first_run)
            roll_big_fish(nodes, rnd, first_run)   # the Big Fish, before the orders (map_try_build)
            roll_orders(nodes, rnd)      # Fence Orders, right after the twists (map_try_build)
            nodes[0]['done'] = True
            return nodes
    return None


def build(seed, first_run=False, stats=None):
    """first_run: a bool (old callers) or a Rules. Returns (nodes, tries) or (None, 50): the
    game would then use map_build_fixed. stats also counts 'tries' (map_try_build calls) and
    'built' (the ones that worked)."""
    rnd = random.Random(seed)
    for t in range(50):
        m = try_build(rnd, first_run, stats)
        if stats is not None:
            stats['tries'] = stats.get('tries', 0) + 1
            stats['built'] = stats.get('built', 0) + (1 if m else 0)
        if m:
            return m, t + 1
    return None, 50


# map_try_build's success rate (%) over seeds 0-1999 before the bungalow (0.5 r6a, measured with
# this file at 62f1189): first run, the other gentle runs, and every later run (notoriety does not
# change the kinds, only the twists). --test asserts the rate stays within 2 points of it.
BUILD_RATE_BEFORE = {'first': 98.1, 'gentle': 98.1, 'normal': 98.7}


def build_scenario(rules):
    """The BUILD_RATE_BEFORE key of a Rules."""
    if rules.first_run:
        return 'first'
    return 'gentle' if rules.gentle else 'normal'


# ------------------------------------------------------------------ checks

def segments(nodes):
    """The road pieces of the map, as in map_paint_roads: per edge A->B, horizontal A -> mx,
    vertical to B.y, horizontal to B (in art px). Returns [(i, j, [(x1,y1,x2,y2), ...])]."""
    out = []
    for i, a in enumerate(nodes):
        for j in a['next']:
            b = nodes[j]
            ax, ay, bx, by = a['x'] // 4, a['y'] // 4, b['x'] // 4, b['y'] // 4
            mx = (ax + bx) // 2
            out.append((i, j, [(ax, ay, mx, ay), (mx, ay, mx, by), (mx, by, bx, by)]))
    return out


def check(nodes, first_run=False):
    """first_run: the first run's map, where every column-1 stop is the cottage (map_roll_kinds).
    Or a Rules: then also the gentle rules and the notoriety ones."""
    rules = as_rules(first_run)
    first_run = rules.first_run
    n = len(nodes)
    assert nodes[0]['kind'] == 'start' and nodes[-1]['kind'] == 'boss'
    # every node reachable from the start, and every node reaches the boss
    seen = {0}; todo = [0]
    while todo:
        i = todo.pop()
        for j in nodes[i]['next']:
            assert j > i, 'edges go to the right'
            assert nodes[j]['col'] == nodes[i]['col'] + 1, 'edges go one column on'
            if j not in seen:
                seen.add(j); todo.append(j)
    assert len(seen) == n, 'unreachable node'
    for i in range(n - 1):
        assert nodes[i]['next'], 'dead end'
    reach = {n - 1}
    for i in range(n - 2, -1, -1):
        if any(j in reach for j in nodes[i]['next']):
            reach.add(i)
    assert len(reach) == n, 'node that cannot reach the boss'
    # 1-2 roads on to the next column (the hideout may fan out to 3)
    for i, a in enumerate(nodes):
        if a['kind'] not in ('start', 'boss'):
            assert 1 <= len(a['next']) <= 2, 'node with %d roads on' % len(a['next'])
    # no crossing roads, and no two roads touching unless they share an end node
    segs = segments(nodes)
    for p in range(len(segs)):
        for q in range(p + 1, len(segs)):
            i1, j1, s1 = segs[p]; i2, j2, s2 = segs[q]
            if {i1, j1} & {i2, j2}:
                continue                                    # roads out of / into the same node join
            for a in s1:
                for b in s2:
                    assert not seg_touch(a, b), 'roads touch: %s %s' % ((i1, j1), (i2, j2))
    # every path: a shop, 3-4 houses; both middle houses on the map; no stop twice in a row
    rooms = [x['room'] for x in nodes]
    assert 'h_townhouse' in rooms and 'h_apartment' in rooms
    for path in paths(nodes):
        kinds = [nodes[i]['kind'] for i in path]
        assert 'shop' in kinds, 'path without a shop'
        assert 3 <= kinds.count('house') <= 4
        for u, v in zip(path, path[1:]):
            assert not same_stop(nodes[u], nodes[v])
    # column 1: the easy houses. Normally one of each (a third stop repeats one of them);
    # on the first run only cottages, so the same house twice in one column is allowed only then.
    first_col = [x['room'] for x in nodes if x['col'] == 1]
    assert all(x['kind'] == 'house' for x in nodes if x['col'] == 1)
    if first_run:
        assert all(r == 'h_cottage' for r in first_col), 'first run: column 1 must be cottages only'
    else:
        assert set(first_col) == set(EASY), 'column 1 must have the tutorial and the cottage'
    # the mansion: no twist, except exactly ['trigger'] at N5
    boss_mods = mods_of(nodes[-1]['mod'])
    if rules.notoriety >= 5:
        assert boss_mods == ['trigger'], 'N5: the mansion must have exactly [trigger], has %s' % boss_mods
    else:
        assert boss_mods == [], 'the mansion has a twist below N5: %s' % boss_mods
    # gentle first nights: column 2 houses are the townhouse or the bungalow, no penthouse before
    # column 3, no bane in columns 1-2
    if rules.gentle:
        for x in nodes:
            if x['kind'] == 'house' and x['col'] == 2:
                assert x['room'] in GENTLE_COL2, 'gentle: column 2 house is %s' % x['room']
            if x['room'] == 'h_apartment':
                assert x['col'] >= 3, 'gentle: penthouse in column %d' % x['col']
            if x['col'] <= 2:
                assert not any(t in BANES for t in mods_of(x['mod'])), 'gentle: bane in column %d' % x['col']
    for x in nodes:
        mods = mods_of(x['mod'])
        if not mods or x['kind'] == 'boss':
            continue
        assert x['kind'] == 'house' and x['room'] in TWIST_ROOMS, 'twist on %s' % x['room']
        for t in mods:
            assert t in BOONS + BANES, 'unknown twist %s' % t
            assert mod_valid(t, x['room']), '%s on %s' % (t, x['room'])
            if t in ('power', 'trigger'):
                assert x['room'] in SECURITY_HOUSES
            if t in ('key', 'bolts'):
                assert x['room'] in LOCKED_DOOR_HOUSES
        assert len(mods) in (1, 2)
        if len(mods) == 2:
            assert x['col'] >= rules.double_col, 'double twist in column %d' % x['col']
            assert mods[0] in BOONS and mods[1] in BANES, 'double must be boon + bane: %s' % mods
            assert set(mods) != {'power', 'trigger'}, 'power + trigger'
            if set(mods) == {'key', 'bolts'}:
                assert LOCKED_DOORS[x['room']] >= 2, 'key + bolts in %s (no door left to bolt)' % x['room']
                assert x['room'] not in ONE_LOCK_HOUSES, 'key + bolts in the one-lock house %s' % x['room']
        if first_run and x['col'] == 1:
            assert not any(t in BANES for t in mods), 'first run: bane in column 1'
    # Fence Orders: only on the 2.5D route houses, only items of that room, bounty <= ORDER_MAX
    for x in nodes:
        o = x.get('order', '')
        if not o:
            continue
        assert x['kind'] == 'house' and x['room'] in TWIST_ROOMS, \
            'order %r on %s %s' % (o, x['kind'], x['room'])
        assert o in [it[0] for it in order_items(x['room'])], 'order %r not in the %s table' % (o, x['room'])
        assert 0 < order_bounty(x['room'], o) <= ORDER_MAX
    # the Big Fish: at most one, a townhouse / penthouse from column BIGFISH_COL on, a double
    # [boon, bane] (checked with the other doubles above), a road 0 -> boss that skips it, and
    # none on the first run or the gentle runs
    fish = [i for i, x in enumerate(nodes) if x.get('big_fish')]
    assert len(fish) <= 1, '%d big fish on one map' % len(fish)
    if rules.first_run or rules.gentle:
        assert not fish, 'big fish on a first / gentle run'
    for i in fish:
        x = nodes[i]
        assert x['kind'] == 'house' and x['room'] in BIGFISH_ROOMS, 'big fish on %s' % x['room']
        assert x['col'] >= BIGFISH_COL, 'big fish in column %d' % x['col']
        mods = mods_of(x['mod'])
        assert len(mods) == 2 and mods[0] in BOONS and mods[1] in BANES, 'big fish twists %s' % mods
        assert big_fish_avoidable(nodes, i), 'big fish %d cannot be skipped' % i
        assert any(i not in p for p in paths(nodes)), 'no path skips the big fish %d' % i
    # no two nodes too close (icons and labels must not overlap)
    for a in nodes:
        for b in nodes:
            if a is not b and a['col'] == b['col']:
                assert abs(a['y'] - b['y']) >= 160
    # the click boxes (map_hit) of two stops never overlap, so a click means one stop
    boxes = [hit_box(x) for x in nodes]
    for p in range(n):
        for q in range(p + 1, n):
            a, b = boxes[p], boxes[q]
            assert not (a[0] <= b[2] and b[0] <= a[2] and a[1] <= b[3] and b[1] <= a[3]), 'click boxes overlap %d %d' % (p, q)


def hit_box(n):
    """map_hit: the GUI box (x1, y1, x2, y2) of a stop's drawn building, roof included, + 8 px."""
    pad = 8
    if icon_key(n) == 'event':
        half, top = 9 * 4, n['y'] + 24 - 16 * 4
    else:
        w, h, rh = ICON[icon_key(n)][:3]
        half, top = (w // 2 + 2) * 4, n['y'] + 24 - (h + rh + 1) * 4
    return (n['x'] - half - pad, top - pad, n['x'] + half + pad, n['y'] + 28 + pad)


def seg_touch(a, b):
    ax1, ay1, ax2, ay2 = min(a[0], a[2]), min(a[1], a[3]), max(a[0], a[2]), max(a[1], a[3])
    bx1, by1, bx2, by2 = min(b[0], b[2]), min(b[1], b[3]), max(b[0], b[2]), max(b[1], b[3])
    if (ax1, ay1) == (ax2, ay2) or (bx1, by1) == (bx2, by2):
        return False                                        # an empty piece (a straight road)
    return ax1 <= bx2 and bx1 <= ax2 and ay1 <= by2 and by1 <= ay2


def paths(nodes):
    out = []
    def walk(i, acc):
        if nodes[i]['kind'] == 'boss':
            out.append(acc[1:-1] + []); return
        for j in nodes[i]['next']:
            walk(j, acc + [j])
    walk(0, [0])
    return out


# ------------------------------------------------------------------ painting (port of scr_map)

def C(h):
    return ((h >> 16) & 255, (h >> 8) & 255, h & 255)


INK = C(0x1c1215)
GROUND, DRIFT, BARE, SPARK = C(0x2c2833), C(0x3a3542), C(0x141218), C(0x514a5c)
ROAD, ROAD_EDGE, TRACK, STEP = C(0x4a4352), C(0x16131a), C(0x3b3542), C(0x6e6578)
PINE, PINE_LO, PINE_SNOW, TRUNK = (24, 48, 37), (16, 32, 25), (138, 131, 150), C(0x2a1c16)
POST, BULB = C(0x221c20), C(0xffe1a7)
ROOF_SNOW = C(0xb8b2c4)
LIT, DARK_WIN = C(0xffc46a), C(0x2a2a3a)
GOLD, GREEN = (255, 214, 74), (110, 200, 110)
UI_TEXT, UI_DIM, UI_FILL, UI_BORDER = (232, 232, 234), (168, 168, 176), (7, 9, 10), (41, 43, 47)
HOVER_LINE = C(0xffe9a8)
LAMP = (255, 176, 96)


def ghash(x, y):
    """style25_hash / tile_hash: a repeatable 0..1 number for a pair of numbers."""
    v = abs(math.sin(x * 12.9898 + y * 78.233) * 43758.5453)
    return v - math.floor(v)


class Pen:
    """map_box: draws art px boxes (x2, y2 not included), darkened while 'dim' is set,
    or all in one colour while 'flat' is set (the hover outline)."""
    def __init__(self, im):
        self.im = im; self.px = im.load(); self.dim = 0.0; self.flat = None; self.lift = 0
    def box(self, x1, y1, x2, y2, col):
        if self.flat is not None:
            col = self.flat
        elif self.dim > 0:
            col = tuple(round(c * (1 - self.dim)) for c in col)
        y1 -= self.lift; y2 -= self.lift
        W, H = self.im.size
        for y in range(max(0, y1), min(H, y2)):
            for x in range(max(0, x1), min(W, x2)):
                self.px[x, y] = col
    def framed(self, x1, y1, x2, y2, col):
        """map_box_framed: a box with a 1 art px INK outline."""
        self.box(x1, y1, x2, y2, INK)
        self.box(x1 + 1, y1 + 1, x2 - 1, y2 - 1, col)


def ground_colour(x, y):
    n = (math.sin(x * 0.07 + y * 0.03) + math.sin(x * 0.023 - y * 0.09) + math.sin((x + y) * 0.05)) / 3
    if n < -0.72: return BARE
    if n > 0.25: return DRIFT
    return GROUND


def paint_ground(pen, rnd):
    """map_paint_ground: the noise in 2x2 art px blocks, then 1900 sparkles."""
    for y in range(0, 270, 2):
        for x in range(0, 480, 2):
            pen.box(x, y, x + 2, y + 2, ground_colour(x, y))
    for _ in range(1900):
        x = rnd.randint(0, 479); y = rnd.randint(0, 269)
        pen.box(x, y, x + 1, y + 1, SPARK)


def road_pieces(nodes):
    return [p for (_, _, s) in segments(nodes) for p in s]


def paint_roads(pen, nodes, trail):
    pieces = road_pieces(nodes)
    for (x1, y1, x2, y2) in pieces:     # map_road_piece, 3 passes: edge, fill, tyre tracks
        lx, ly, hx, hy = min(x1, x2), min(y1, y2), max(x1, x2), max(y1, y2)
        pen.box(lx - 4, ly - 4, hx + 5, hy + 5, ROAD_EDGE)
    for (x1, y1, x2, y2) in pieces:
        lx, ly, hx, hy = min(x1, x2), min(y1, y2), max(x1, x2), max(y1, y2)
        pen.box(lx - 3, ly - 3, hx + 4, hy + 4, ROAD)
    for (x1, y1, x2, y2) in pieces:
        lx, ly, hx, hy = min(x1, x2), min(y1, y2), max(x1, x2), max(y1, y2)
        if y1 == y2:
            pen.box(lx, ly - 2, hx + 1, ly - 1, TRACK); pen.box(lx, ly + 2, hx + 1, ly + 3, TRACK)
        else:
            pen.box(lx - 2, ly, lx - 1, hy + 1, TRACK); pen.box(lx + 2, ly, lx + 3, hy + 1, TRACK)
    # footprints on the roads already walked (map_paint_steps)
    for (i, j) in trail:
        a, b = nodes[i], nodes[j]
        ax, ay, bx, by = a['x'] // 4, a['y'] // 4, b['x'] // 4, b['y'] // 4
        mx = (ax + bx) // 2
        k = 0
        for (x1, y1, x2, y2) in [(ax, ay, mx, ay), (mx, ay, mx, by), (mx, by, bx, by)]:
            n = max(abs(x2 - x1), abs(y2 - y1))
            sx = (x2 > x1) - (x2 < x1); sy = (y2 > y1) - (y2 < y1)
            for t in range(0, n, 4):
                side = 1 if k % 2 else -1
                k += 1
                px, py = x1 + sx * t, y1 + sy * t
                if y1 == y2: pen.box(px, py + side, px + 1, py + side + 1, STEP)
                else: pen.box(px + side, py, px + side + 1, py + 1, STEP)


def near_road(pieces, x, y, gap):
    for (x1, y1, x2, y2) in pieces:
        lx, ly, hx, hy = min(x1, x2), min(y1, y2), max(x1, x2), max(y1, y2)
        if lx - gap - 4 <= x <= hx + gap + 4 and ly - gap - 4 <= y <= hy + gap + 4:
            return True
    return False


def near_node(nodes, x, y):
    for n in nodes:
        if abs(x - n['x'] // 4) < 24 and abs(y - n['y'] // 4) < 22:
            return True
    return False


def paint_tree(pen, x, y):
    """map_paint_tree: a 9x13 pine, (x, y) = the top of the tree."""
    for t in range(5):
        w = 2 * t + 1
        pen.box(x - t, y + 2 * t, x + t + 1, y + 2 * t + 1, PINE_LO)
        pen.box(x - t, y + 2 * t + 1, x + t + 1, y + 2 * t + 2, PINE)
        pen.box(x - t, y + 2 * t, x - t + 1, y + 2 * t + 1, PINE_SNOW)
    pen.box(x, y + 10, x + 1, y + 13, TRUNK)


def paint_trees(pen, nodes, rnd):
    pieces = road_pieces(nodes)
    placed = []
    for _ in range(140):
        x = rnd.randint(4, 472); y = rnd.randint(24, 254)
        if near_node(nodes, x, y + 6) or near_road(pieces, x, y + 6, 6):   # its middle
            continue
        if near_road(pieces, x, y + 12, 2):
            continue
        placed.append((x, y))
    placed.sort(key=lambda p: p[1])
    for (x, y) in placed:
        paint_tree(pen, x, y)
    return placed


def lamp_spots(nodes):
    """map_lamp_spots: one lamp every 110 art px along each road, alternating sides."""
    out = []
    pieces = []
    for p in road_pieces(nodes):
        if p not in pieces and (p[0], p[1]) != (p[2], p[3]):
            pieces.append(p)
    side = 1; walked = 55
    for (x1, y1, x2, y2) in pieces:
        n = abs(x2 - x1) + abs(y2 - y1)
        sx = (x2 > x1) - (x2 < x1); sy = (y2 > y1) - (y2 < y1)
        for t in range(n):
            walked += 1
            if walked >= 110:
                px, py = x1 + sx * t, y1 + sy * t
                if y1 == y2: lx, ly = px, py + side * 6 + (8 if side > 0 else 0)
                else: lx, ly = px + side * 7, py + 4
                if not near_node(nodes, lx, ly):
                    out.append((lx, ly)); walked = 0; side = -side
    return out


def paint_lamps(pen, lamps):
    for (x, y) in lamps:      # (x, y) = the foot of the post
        pen.box(x, y - 8, x + 1, y, POST)
        pen.box(x, y - 9, x + 1, y - 8, BULB)


def roof(pen, cx, ty, half, h, col):
    """map_roof: a pitched roof over a wall top at ty: rows get narrower upwards, snow on both slopes."""
    for r in range(h):
        w = round(half * (h - r) / h)
        y = ty - 1 - r
        pen.box(cx - w - 1, y, cx + w + 1, y + 1, INK)
        if w >= 1:
            pen.box(cx - w, y, cx + w, y + 1, col)
            pen.box(cx - w, y, cx - w + 1, y + 1, ROOF_SNOW)
            pen.box(cx + w - 1, y, cx + w, y + 1, ROOF_SNOW)
    pen.box(cx - 1, ty - 1 - h, cx + 1, ty - h, INK)


def window(pen, x, y, lit):
    pen.framed(x, y, x + 4, y + 4, LIT if lit else DARK_WIN)


def door(pen, cx, by, col, taped):
    pen.framed(cx - 2, by - 6, cx + 2, by, col)
    if taped:     # police tape across the door
        for i in range(5):
            c = C(0xe8c84a) if i % 2 == 0 else INK
            pen.box(cx - 3 + i + (1 if i > 2 else 0), by - 4 + (i // 2) - 1, cx - 2 + i + (1 if i > 2 else 0), by - 3 + (i // 2) - 1, c)


ICON = {   # map_icon_look: walls w x h, roof height, wall colour, roof colour, windows
    'start': (22, 12, 7, C(0x5a3a2e), C(0x2a2030), 2),
    'easy': (20, 11, 7, C(0x6a4834), C(0x3a2222), 2),
    'h_townhouse': (30, 14, 10, C(0x5a3a2e), C(0x2a2030), 3),
    'h_apartment': (18, 20, 4, C(0x4e4450), C(0x2a2030), 6),
    'h_bungalow': (30, 9, 5, C(0x70543c), C(0x342628), 3),   # "bung": low and wide
    'boss': (44, 18, 14, C(0x5e5056), C(0x221a26), 5),
    'shop': (22, 11, 6, C(0x3e4a5a), C(0x2a2a34), 2),
    'den': (18, 10, 6, C(0x3a3028), C(0x221c22), 1),
}


def icon_key(n):
    if n['kind'] in ('start', 'boss', 'shop', 'den'): return n['kind']
    if n['kind'] == 'house':
        return n['room'] if n['room'] in ('h_townhouse', 'h_apartment', 'h_bungalow') else 'easy'
    return 'event'


def icon_windows(n):
    """map_icon_windows: top-left corners (art px) of the stop's 4 x 4 windows."""
    key = icon_key(n)
    if key == 'event':
        return []
    w, h, rh, wall, rf, wins = ICON[key]
    cx = n['x'] // 4
    x1 = cx - w // 2; ty = n['y'] // 4 + 6 - h
    if key == 'h_apartment':                 # a tower: 2 columns x 3 rows
        return [(x1 + 3 + k * 8, ty + 3 + r * 5) for r in range(3) for k in range(2)]
    if key == 'den':
        return [(x1 + 2, ty + 3)]
    out = []
    span = w - 9
    for k in range(wins):
        wx = x1 + 3 + k * span // (wins - 1)
        if abs(wx + 2 - cx) < 4:
            continue                         # leave the door free
        out.append((wx, ty + 3))
    return out


def icon(pen, n, state):
    """map_icon_draw: the node's little building (or the event signpost), bottom-centre at
    (x, y + 6) art px. state: go / current / done / locked."""
    cx, by = n['x'] // 4, n['y'] // 4 + 6
    lit = state in ('go', 'current')
    pen.dim = 0.4 if state == 'locked' else 0.0
    key = icon_key(n)
    if key == 'event':
        pen.framed(cx - 1, by - 14, cx + 1, by, C(0x3a261c))
        pen.framed(cx - 7, by - 16, cx + 6, by - 10, C(0x6a4834))
        for (gx, gy) in [(-1, -15), (0, -15), (1, -14), (0, -13), (0, -11)]:   # the "?"
            pen.box(cx + gx, by + gy, cx + gx + 1, by + gy + 1, UI_TEXT)
        pen.dim = 0.0
        return
    w, h, rh, wall, rf, wins = ICON[key]
    x1 = cx - w // 2; x2 = x1 + w; ty = by - h
    if key == 'boss':                        # two chimneys behind the roof
        pen.framed(x1 + 8, ty - rh + 2, x1 + 11, ty - rh + 7, wall)
        pen.framed(x2 - 11, ty - rh + 2, x2 - 8, ty - rh + 7, wall)
    roof(pen, cx, ty, w // 2 + 2, rh, rf)
    pen.framed(x1, ty, x2, by, wall)
    pen.box(x1 - 2, by, x2 + 2, by + 1, C(0x0e0b0e))   # shadow line
    for (wx, wy) in icon_windows(n):         # map_icon_windows
        window(pen, wx, wy, lit)
    if key == 'den':
        pen.box(x2 - 5, ty + 2, x2 - 2, ty + 5, (240, 240, 240))           # the die sign
        pen.box(x2 - 4, ty + 3, x2 - 3, ty + 4, INK)
        pen.box(cx + 3, by - 6, cx + 5, by - 4, C(0x7adf7a))                # green lantern
    if key == 'shop':                        # striped awning over the shop window
        for k in range(0, w, 2):
            pen.box(x1 + k, ty - 1, x1 + k + 2, ty + 2, C(0xb8443a) if (k // 2) % 2 == 0 else C(0xe8dcc0))
    if key == 'start':
        pen.framed(x2 - 9, by - 6, x2 - 1, by, C(0x3a3a44))                # garage door
        door(pen, cx - 3, by, C(0xa02f2a), False)
    else:
        door(pen, cx, by, C(0x3a2418), state == 'done' and n['kind'] in ('house', 'boss'))
    pen.dim = 0.0


def node_state(nodes, i, here):
    if i == here: return 'current'
    if i in nodes[here]['next']: return 'go'
    if nodes[i]['done']: return 'done'
    return 'locked'


MOD_TEXT = {'power': ('Power cut', 'Fuse already off: cameras and lasers dead, darker'),
            'big': ('Big score', 'Everything here is worth 1.5x'),
            'key': ('Spare key', 'One locked door was left open'),
            'light': ('Light sleepers', 'Sleepers hear you from 1.5x as far'),
            'trigger': ('Hair trigger', 'Alarm gives 6 s; cameras spot you 25% faster'),
            'bolts': ('Deadbolts', 'Locked doors: +1 pin, kicks need 2 hits')}
BANE_RED = (235, 64, 52)        # TWIST_BANE_COLOUR
RANK_COLOUR = {'S': (255, 214, 74), 'A': (46, 204, 113), 'B': (90, 200, 255), 'C': (230, 230, 230),
               'D': (150, 150, 160)}   # SCORE_*_COLOUR (results_rank_colour in scr_score)
RISKY_TEXT = "Risky: +30% cash, +1 REP at rank B or better"


def node_name(n):
    k = n['kind']
    if k in ('house', 'boss'):
        return {'tutorial': 'Tutorial', 'h_cottage': 'The Cottage', 'h_bungalow': 'The Bungalow',
                'h_townhouse': 'The Townhouse', 'h_apartment': 'The Penthouse', 'h_mansion': 'The Mansion'}[n['room']]
    return {'start': 'Hideout', 'shop': 'Shop', 'den': 'Dice Den', 'event': '???'}[k]


MAP_PIPS_W = 42                 # scr_map: GUI px the Mansion's intel pips add to its label


def label_layout(nodes, i, here, scouted, measure, old=False):
    """map_draw_labels: what the label of stop i shows and where its panel is. measure(text) is
    the width of 26 px text. The Big Fish shows its 2 diamonds and then the fish; a robbed stop
    (a 'rank') only its rank letter (and the fish); labels with a fish or a rank drop "The ".
    old=True: the label as 0.8 drew it (no fish, no rank), to tell new overlaps from old ones."""
    n = nodes[i]
    if old:
        n = dict(n, big_fish=False, rank='')
        nodes = nodes[:i] + [n] + nodes[i + 1:]
    st = node_state(nodes, i, here)
    fish = bool(n.get('big_fish'))
    rank = n.get('rank', '') or ''
    # map_mod_shown: the mansion's twist (N5) and the Big Fish's are always shown
    mods = mods_of(n['mod']) if (scouted or st in ('go', 'current') or n['kind'] == 'boss' or fish) else []
    order = n.get('order', '')
    if rank:
        mods, order = [], ''             # robbed: only the trophy is left
    text = node_name(n)
    if (fish or rank) and text.startswith('The '):
        text = text[4:]
    w = measure(text)
    extra = 18 * len(mods) + (16 if fish else 0) + (24 if order else 0) + (30 if rank else 0)
    # the Mansion, not robbed yet (1.1): 3 intel pips after the name (MAP_PIPS_W, map_draw_labels);
    # old=True leaves them out, so a pip strip that makes a new overlap fails --test
    pips = n['kind'] == 'boss' and not rank and not old
    if pips:
        extra += MAP_PIPS_W
    # a Big Fish label (2 diamonds + fish, maybe a crate) moves a quarter of its glyphs to the
    # left, so it reaches less far into the next column's label (half would hit the column
    # before it; --test checks both); other labels keep the name centred on the stop
    sx = -round(extra / 4) if fish else 0
    return dict(text=text, w=w, mods=mods, fish=fish, order=order, rank=rank, sx=sx, pips=pips,
                x1=n['x'] + sx - w / 2 - 14, y1=n['y'] + 52, x2=n['x'] + sx + w / 2 + 14 + extra, y2=n['y'] + 88)


def fish_dim(dim, rank):
    """map_draw_labels: how dimmed the Big Fish is. Landed (rank C+): bright; missed (rank D):
    dimmed (0.4) even while it is the current stop; not robbed: like the label (dim)."""
    if rank == 'D':
        return max(dim, 0.4)
    return 0 if rank else dim


def label_overlaps(nodes, here, scouted, measure, old=False):
    """The pairs of stops whose label panels overlap: [(i, j)]. old=True: as 0.8 drew them."""
    boxes = [label_layout(nodes, i, here, scouted, measure, old) for i in range(len(nodes))]
    out = []
    for p in range(len(boxes)):
        for q in range(p + 1, len(boxes)):
            a, b = boxes[p], boxes[q]
            if a['x1'] < b['x2'] and b['x1'] < a['x2'] and a['y1'] < b['y2'] and b['y1'] < a['y2']:
                out.append((p, q))
    return out


def render(nodes, out, here=0, trail=(), scouted=False, hover=-1, seed=1, cash=0, picks=3, coins=0, goal=False,
           notoriety=0):
    """Draws the map into out (a PNG). Returns the label panels that overlap: [(node, node)]."""
    overlaps = []
    from PIL import Image, ImageDraw, ImageFont
    import numpy as np
    im = Image.new('RGB', (480, 270))
    pen = Pen(im)
    rnd = random.Random(seed)
    paint_ground(pen, rnd)
    paint_roads(pen, nodes, trail)
    paint_trees(pen, nodes, rnd)
    lamps = lamp_spots(nodes)
    paint_lamps(pen, lamps)
    for i, n in enumerate(nodes):
        icon(pen, n, node_state(nodes, i, here))
    a = np.asarray(im).astype(np.float32)
    yy, xx = np.mgrid[0:270, 0:480]
    def glow(gx, gy, d, alpha):
        v = np.clip(1 - np.sqrt((xx - gx) ** 2 + (yy - gy) ** 2) / (d / 2), 0, 1) ** 2
        a[...] += v[..., None] * np.array(LAMP) * alpha
    for (x, y) in lamps:
        glow(x + 0.5, y - 8.5, 32, 0.30)
    for i, n in enumerate(nodes):
        if node_state(nodes, i, here) in ('go', 'current') and icon_key(n) != 'event':
            for (wx, wy) in icon_windows(n):  # one 20 art px glow per lit window
                glow(wx + 2, wy + 2, 20, 0.35 if i != hover else 0.5)
    v = 1 - 0.5 * (((xx - 240) / 240) ** 2 + ((yy - 135) / 135) ** 2) / 2   # spr_vignette, x0.5
    a *= np.clip(v, 0, 1)[..., None]
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    # hover: the icon one art px higher with a light outline (drawn after the vignette, like o_map)
    if hover >= 0:
        pen = Pen(im)
        n = nodes[hover]
        pen.lift = 1
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            m = dict(n); m['x'] += dx * 4; m['y'] += dy * 4
            pen.flat = HOVER_LINE; icon(pen, m, 'go')
        pen.flat = None
        icon(pen, n, 'go')
    big = im.resize((1920, 1080), Image.NEAREST)
    d = ImageDraw.Draw(big, 'RGBA')
    for i, n in enumerate(nodes):             # gold rings
        st = node_state(nodes, i, here)
        if st != 'go': continue
        cx, cy = n['x'] // 4, n['y'] // 4 + 7
        thick = 2 if i == hover else 1
        al = 255 if i == hover else int(255 * 0.8)
        for t in range(thick):
            for ang in range(0, 360, 3):
                px = round(cx + (17 - t) * math.cos(math.radians(ang)))
                py = round(cy + (5 - t) * math.sin(math.radians(ang)))
                if py >= cy - 1 or abs(px - cx) > 12 - 4 * t:     # behind the house: hidden
                    d.rectangle([px * 4, py * 4, px * 4 + 3, py * 4 + 3], fill=GOLD + (al,))
    # burglar next to the current node
    from burglar import frames as bframes, PAL
    rows = bframes()['down0']                  # global.s25_burglar frame 0: origin at the feet (8, 22)
    n = nodes[here]
    bx, by = n['x'] // 4 + 14 - 8, n['y'] // 4 + 6 - 22
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != '.':
                d.rectangle([(bx + x) * 4, (by + y) * 4, (bx + x) * 4 + 3, (by + y) * 4 + 3], fill=PAL[c])
    font = lambda px: ImageFont.truetype(f'{P}/datafiles/LilitaOne-Regular.ttf', px)
    F26, F34, F22 = font(26), font(34), font(22)

    def panel(x1, y1, x2, y2, border=UI_BORDER, alpha=1.0):
        d.rounded_rectangle([x1, y1, x2, y2], 6, fill=border + (int(242 * alpha),))
        d.rounded_rectangle([x1 + 2, y1 + 2, x2 - 2, y2 - 2], 5, fill=UI_FILL + (int(224 * alpha),))
    label_boxes = []                     # (node, x1, y1, x2, y2) of every label panel
    for i, n in enumerate(nodes):
        st = node_state(nodes, i, here)
        col = {'go': UI_TEXT, 'current': GREEN}.get(st, UI_DIM)
        lab = label_layout(nodes, i, here, scouted, lambda txt: d.textlength(txt, font=F26))
        t, w, mods, fish, order, rank = lab['text'], lab['w'], lab['mods'], lab['fish'], lab['order'], lab['rank']
        cx, ty = n['x'] + lab['sx'], n['y'] + 56
        lx2 = lab['x2']
        label_boxes.append((i, lab['x1'], lab['y1'], lab['x2'], lab['y2']))
        panel(lab['x1'], ty - 4, lx2, ty + 32, GOLD if i == hover else UI_BORDER)
        d.text((cx - w / 2, ty - 1), t, font=F26, fill=col)
        for k, t in enumerate(mods):     # one diamond per twist: gold boon, red bane
            mx, my = cx + w / 2 + 16 + k * 18, ty + 14
            d.polygon([(mx, my - 6), (mx + 6, my), (mx, my + 6), (mx - 6, my)],
                      fill=BANE_RED if t in BANES else GOLD)
        dim = 0.4 if st in ('locked', 'done') else 0
        gx = cx + w / 2 + len(mods) * 18   # where the glyphs go on
        if fish:                         # map_draw_fish: 8 x 5 squares of 2 px, landed = bright
            fdim = fish_dim(dim, rank)
            fa = int(255 * (1 - fdim))
            fl, ft = round(gx + 16) - 8, round(ty + 14) - 5
            for (x1, y1, x2, y2, c) in FISH_BOXES:
                d.rectangle([fl + x1, ft + y1, fl + x2 - 1, ft + y2 - 1], fill=c + (fa,))
            gx += 16
        if rank:                         # results_rank_colour
            d.text((lx2 - 20, ty + 14), rank, font=F26, fill=RANK_COLOUR.get(rank, RANK_COLOUR['D']), anchor='mm')
        if order:                        # map_draw_order_glyph: 5 x 4 art px, a darker lid line
            gold = tuple(round(c * (1 - dim)) for c in GOLD)
            lid = tuple(round((g * 0.55 + k * 0.45) * (1 - dim)) for g, k in zip(GOLD, INK))
            ax = round((gx + 20) / 4) - 2
            ay = round((ty + 14) / 4) - 2
            d.rectangle([ax * 4, ay * 4, (ax + 5) * 4 - 1, (ay + 4) * 4 - 1], fill=gold)
            d.rectangle([ax * 4, (ay + 1) * 4, (ax + 5) * 4 - 1, (ay + 2) * 4 - 1], fill=lid)
            gx += 24
        if lab['pips']:                  # intel_draw_pips: 3 pips of 8 px, 4 px apart, 10 px after the glyphs
            have = n.get('intel', 0)
            for k in range(3):
                px0, py0 = round(gx + 10 + k * 12), round(ty + 14 - 4)
                d.rectangle([px0, py0, px0 + 7, py0 + 7], fill=GOLD if k < have else UI_DIM + (102,))
    # labels must not run into each other (a long Big Fish label with its rank letter)
    for p in range(len(label_boxes)):
        for q in range(p + 1, len(label_boxes)):
            _, ax1, ay1, ax2, ay2 = label_boxes[p]
            _, bx1, by1, bx2, by2 = label_boxes[q]
            if ax1 < bx2 and bx1 < ax2 and ay1 < by2 and by1 < ay2:
                overlaps.append((label_boxes[p][0], label_boxes[q][0]))
    if hover >= 0 and (nodes[hover].get('rank', '') or ''):
        hover_panel = False              # map_draw_mod_panel: a robbed stop's twists/order/payout are spent
    else:
        hover_panel = hover >= 0
    hfish = hover_panel and bool(nodes[hover].get('big_fish'))
    hmods = mods_of(nodes[hover]['mod']) if hover_panel else []
    if hmods and not (scouted or hfish or node_state(nodes, hover, here) in ('go', 'current') or nodes[hover]['kind'] == 'boss'):
        hmods = []                       # twists not shown yet (the boss house's twist always is)
    horder = nodes[hover].get('order', '') if hover_panel else ''
    if hmods or horder:
        # map_draw_mod_panel: one "Title: text" line per twist, + the Risky line for a bane house,
        # + the ORDER line (always shown, so it also opens for an order without a twist)
        n = nodes[hover]
        risky = any(t in BANES for t in hmods)
        otitle = 'ORDER: '
        otext = '%s  +$%s bounty, +%d REP' % (horder, format(order_bounty(n['room'], horder), ','), ORDER_REP)
        w = 0
        if hfish:
            w = d.textlength('BIG FISH: ', font=F26) + d.textlength(BIGFISH_TEXT, font=F22)
        for t in hmods:
            title, text = MOD_TEXT[t]
            w = max(w, d.textlength(title + ': ', font=F26) + d.textlength(text, font=F22))
        if risky:
            w = max(w, d.textlength(RISKY_TEXT, font=F22))
        if horder:
            w = max(w, d.textlength(otitle, font=F26) + d.textlength(otext, font=F22))
        w += 32
        h = 16 + 36 * ((1 if hfish else 0) + len(hmods) + (1 if risky else 0) + (1 if horder else 0))
        x1 = min(n['x'] + 100, 1896 - w); y1 = n['y'] - 40
        if x1 < n['x'] + 100:                          # no room on the right: above it
            y1 = n['y'] - 70 - h
            if y1 < 24 and n['x'] - 100 - w >= 24:     # no room above either: left of it
                x1, y1 = n['x'] - 100 - w, n['y'] - 40
        x1 = max(24, min(x1, max(24, 1896 - w)))
        y1 = max(24, min(y1, 1056 - h))
        panel(x1, y1, x1 + w, y1 + h, GOLD)
        assert 0 <= x1 and x1 + w <= 1920 and 0 <= y1 and y1 + h <= 1080, 'mod panel off the screen'
        y = y1 + 26
        if hfish:
            d.text((x1 + 16, y), 'BIG FISH: ', font=F26, fill=BIGFISH_GOLD, anchor='lm')
            d.text((x1 + 16 + d.textlength('BIG FISH: ', font=F26), y + 1), BIGFISH_TEXT, font=F22, fill=GOLD,
                   anchor='lm')
            y += 36
        for t in hmods:
            title, text = MOD_TEXT[t]
            d.text((x1 + 16, y), title + ': ', font=F26, fill=BANE_RED if t in BANES else GOLD, anchor='lm')
            d.text((x1 + 16 + d.textlength(title + ': ', font=F26), y + 1), text, font=F22, fill=UI_DIM, anchor='lm')
            y += 36
        if risky:
            d.text((x1 + 16, y), RISKY_TEXT, font=F22, fill=GOLD, anchor='lm')
            y += 36
        if horder:
            d.text((x1 + 16, y), otitle, font=F26, fill=GOLD, anchor='lm')
            d.text((x1 + 16 + d.textlength(otitle, font=F26), y + 1), otext, font=F22, fill=GOLD, anchor='lm')
    head = f'Cash ${cash:,}      Lockpicks {picks}      Coins {coins}'
    head_w = d.textlength(head, font=F34)
    chip = 'N%d' % notoriety
    chip_w = d.textlength(chip, font=F26) + 24 if notoriety > 0 else 0
    panel(24, 24, 24 + head_w + 48 + (chip_w + 20 if notoriety > 0 else 0), 92)
    d.text((48, 36), head, font=F34, fill=UI_TEXT)
    if notoriety > 0:      # map_draw_header: the red-bordered "N3" chip after the coins
        cx1 = 48 + head_w + 20
        panel(cx1, 38, cx1 + chip_w, 78, BANE_RED)
        d.text((cx1 + chip_w / 2, 58), chip, font=F26, fill=BANE_RED, anchor='mm')
    foot = 'Click a lit house to go there' + ('      Town map: every twist shown' if scouted else '')
    if goal:      # map_draw_header: the first runs (global.save.runs < 3) say what the run is for
        foot = 'Goal: reach the Mansion and steal the Diamonds      ' + foot
    panel(24, 1000, 24 + d.textlength(foot, font=F26) + 40, 1056)
    d.text((44, 1010), foot, font=F26, fill=UI_DIM)
    big.save(out)
    return overlaps


HOUSE_ROOMS = ('tutorial', 'h_cottage', 'h_bungalow', 'h_townhouse', 'h_apartment', 'h_mansion')


def room_order():
    """The room names in test1.yyp's RoomOrderNodes: room N in GML is the Nth of them."""
    try:
        txt = open(os.path.join(P, 'test1.yyp')).read()
        part = txt[txt.index('"RoomOrderNodes"'):]
        part = part[:part.index(']')]
        import re
        return re.findall(r'"name":"([^"]+)"', part)
    except (OSError, ValueError):
        return []


def room_name(r, kind):
    """A dumped room as a room name, or None. map_debug_dump writes names ("" = none); older or
    hand-made dumps may hold a room number or GM 2024's "@ref room(N)"."""
    import re
    order = room_order()
    if isinstance(r, bool) or r is None or r == '' or r == -1:
        name = None
    elif isinstance(r, (int, float)):
        name = order[int(r)] if 0 <= int(r) < len(order) else None
    else:
        m = re.search(r'room\((\d+)\)', r)
        if m:
            k = int(m.group(1))
            name = order[k] if k < len(order) else None
        else:
            name = r.split()[-1] if r.split() else None
    if kind == 'boss':
        return 'h_mansion'
    if kind == 'house' and name not in HOUSE_ROOMS:
        return 'tutorial'      # unknown house: draw something instead of failing
    return name if kind == 'house' else None


def load_dump(path):
    """Reads a "MAP JSON:" line's JSON (the line itself, or just the JSON after it).
    Returns (nodes, here, trail, seed). Accepts map_debug_dump's {node, trail, seed, map}
    and a bare list of nodes (older dumps of global.map)."""
    txt = open(path).read()
    if 'MAP JSON:' in txt:
        txt = txt[txt.index('MAP JSON:') + len('MAP JSON:'):]
    data = json.JSONDecoder().raw_decode(txt.strip())[0]
    if isinstance(data, list):
        data = {'map': data}
    nodes = []
    for n in data['map']:
        kind = n.get('kind', 'house')
        nodes.append(dict(x=int(n['x']), y=int(n['y']), kind=kind, room=room_name(n.get('room'), kind),
                          next=[int(j) for j in n.get('next', [])], done=bool(n.get('done', False)),
                          mod=mods_of(n.get('modifier', n.get('mod', ''))), col=int(n.get('col', 0)),
                          order=n.get('order', '') if isinstance(n.get('order', ''), str) else '',
                          big_fish=bool(n.get('big_fish', False)),
                          rank=n.get('rank', '') if isinstance(n.get('rank', ''), str) else ''))
    here = int(data.get('node', 0))
    trail = [(int(t[0]), int(t[1])) for t in data.get('trail', [])]
    seed = int(data.get('seed', 1))
    return nodes, here, trail, seed


def dump_json(nodes, here, trail, seed):
    """The same JSON as map_debug_dump writes ("MAP JSON: ..."), for --write-json."""
    out = []
    for n in nodes:
        out.append(dict(x=n['x'], y=n['y'], kind=n['kind'], next=n['next'], done=n['done'], col=n['col'],
                        modifier=n['mod'] if n['mod'] else '', room=n['room'] or '', order=n.get('order', ''),
                        big_fish=bool(n.get('big_fish')), rank=n.get('rank', '')))
    return 'MAP JSON: ' + json.dumps(dict(node=here, trail=[list(t) for t in trail], seed=seed, map=out))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--test', type=int, default=0)
    ap.add_argument('--render', type=int, nargs='*', default=[])
    ap.add_argument('--json')
    ap.add_argument('--out', default='.')
    ap.add_argument('--at', type=int, default=0)
    ap.add_argument('--hover', type=int, default=-1)
    ap.add_argument('--scouted', action='store_true')
    ap.add_argument('--write-json', action='store_true', help='--render also writes DIR/map_seedN.json (map_debug_dump format)')
    ap.add_argument('--first-run', action='store_true', help='the first run: the same as --runs 0')
    ap.add_argument('--runs', type=int, default=None, help='global.save.runs (default %d)' % TIP_RUNS)
    ap.add_argument('--notoriety', type=int, default=0, help='the run\'s notoriety level 0-5')
    ap.add_argument('--hover-fish', action='store_true', help='--render: the mouse over the Big Fish (if any)')
    ap.add_argument('--ranks', default='', help='--render: rank letters of robbed stops, e.g. 1:A,4:B '
                    '(the trophy trail; "trail" = every house on the walked road to --at gets a rank)')
    a = ap.parse_args()
    runs = a.runs if a.runs is not None else (0 if a.first_run else TIP_RUNS)
    rules = Rules(runs=runs, notoriety=a.notoriety)
    a.first_run = rules       # build / check / roll_* take a Rules where they took first_run
    if a.test:
        tries = []; stats = {'cols5': 0, 'cols6': 0, 'mods': 0, 'paths': 0}
        tw = dict(houses=0, twisted=0, singles=0, single_banes=0, late=0, late_doubles=0, bane_houses=0,
                  col2=0, col2_doubles=0)
        check_order_tables()             # Fence Orders: the tables match scr_map.gml and the generators
        # the Mansion's intel pips (1.1): the label width matches scr_map's MAP_PIPS_W
        _mp = re.search(r'#macro\s+MAP_PIPS_W\s+(\d+)', open(f'{P}/scripts/scr_map/scr_map.gml').read())
        assert _mp and int(_mp.group(1)) == MAP_PIPS_W, 'MAP_PIPS_W differs from scr_map.gml'
        od = dict(houses=0, ordered=0, items={}, bounty=0, rooms={})
        # map_build's tries and map_try_build's kind rolls (map_roll_kinds until map_kinds_ok), per column count
        retry = {5: [0, 0, 0], 6: [0, 0, 0]}   # maps, build tries, kind rolls
        fallback = 0
        fish = dict(maps=0, rooms={}, cols={})   # maps with a Big Fish, per room, per column
        # Labels (map_draw_labels): walk one random road per map, robbing every house on it (the
        # trophy trail's rank letters), and check the labels at every step. Labels with a fish
        # or a rank must never overlap another label; other overlaps (0.8 twists / orders on the
        # stops you can go to) are only counted.
        from PIL import ImageFont
        f26 = ImageFont.truetype(f'{P}/datafiles/LilitaOne-Regular.ttf', 26)
        measure = lambda txt: f26.getlength(txt)
        lab = dict(views=0, old=0, was=0)
        # the fish's dim (map_draw_labels): a fish missed at rank D is dimmed even as the current stop
        assert fish_dim(0, 'D') == 0.4 and fish_dim(0.4, 'D') == 0.4, 'a rank-D Big Fish must be dimmed'
        assert all(fish_dim(d, r) == 0 for d in (0, 0.4) for r in 'SABC'), 'a landed Big Fish must be bright'
        assert fish_dim(0, '') == 0 and fish_dim(0.4, '') == 0.4, 'an unrobbed Big Fish dims like its label'
        check_gml_mirrors()              # the bungalow's rolls, icon and title match scr_map / scr_score
        bt = dict(tries=0, built=0)      # map_try_build calls and successes (build success rate)
        bung = dict(houses=0, bung=0, col2=0, col2_bung=0)
        for s in range(a.test):
            st = {}
            m, t = build(s, rules, st)
            bt['tries'] += st.get('tries', 0)
            bt['built'] += st.get('built', 0)
            if m:
                for n in m:
                    if n['kind'] == 'house' and n['col'] >= 2:
                        bung['houses'] += 1
                        bung['bung'] += 1 if n['room'] == 'h_bungalow' else 0
                        if n['col'] == 2:
                            bung['col2'] += 1
                            bung['col2_bung'] += 1 if n['room'] == 'h_bungalow' else 0
            if not m:
                fallback += 1
                continue
            check(m, rules)
            tries.append(t)
            mid = m[-1]['col'] - 1
            stats['cols%d' % mid] += 1
            retry[mid][0] += 1; retry[mid][1] += t; retry[mid][2] += st.get('rolls', 0)
            stats['mods'] += sum(1 for n in m if n['mod'])
            walk = random.Random(10007 + s)           # not the map's own random numbers
            road = walk.choice(paths(m))
            mm = [dict(x) for x in m]
            for k in range(len(road) + 1):
                here = road[k - 1] if k else 0
                for i in road[:k]:
                    mm[i]['done'] = True
                    if mm[i]['kind'] == 'house':
                        mm[i]['rank'] = walk.choice('SABCD')
                lab['views'] += 1
                bad = label_overlaps(mm, here, False, measure)
                # the Mansion's label with its intel pips (1.1) stays on the screen
                lb = label_layout(mm, len(mm) - 1, here, False, measure)
                assert lb['x2'] <= 1920 - 8, 'seed %d: the Mansion label ends at x %.0f (off the screen)' % (s, lb['x2'])
                was = label_overlaps(mm, here, False, measure, old=True)
                for (i, j) in bad:
                    assert (i, j) in was, 'seed %d at %d: labels %d and %d overlap (not in 0.8)' % (s, here, i, j)
                lab['old'] += 1 if bad else 0
                lab['was'] += 1 if was else 0
            for n in m:
                if n.get('big_fish'):
                    fish['maps'] += 1
                    fish['rooms'][n['room']] = fish['rooms'].get(n['room'], 0) + 1
                    fish['cols'][n['col']] = fish['cols'].get(n['col'], 0) + 1
            for n in m:
                if n['kind'] == 'house' and order_items(n['room']):
                    od['houses'] += 1
                    r = od['rooms'].setdefault(n['room'], [0, 0])
                    r[0] += 1
                    if n['order']:
                        od['ordered'] += 1
                        r[1] += 1
                        key = (n['room'], n['order'])
                        od['items'][key] = od['items'].get(key, 0) + 1
                        od['bounty'] += order_bounty(n['room'], n['order'])
                if n['kind'] != 'house' or n['room'] not in TWIST_ROOMS:
                    continue
                if n.get('big_fish'):
                    continue             # its double is map_roll_big_fish's, not map_roll_mods'
                mods = mods_of(n['mod'])
                tw['houses'] += 1
                tw['twisted'] += 1 if mods else 0
                tw['bane_houses'] += 1 if any(t in BANES for t in mods) else 0
                if len(mods) == 1:
                    tw['singles'] += 1
                    tw['single_banes'] += 1 if mods[0] in BANES else 0
                if n['col'] >= rules.double_col:
                    tw['late'] += 1
                    tw['late_doubles'] += 1 if len(mods) == 2 else 0
                if n['col'] == 2:
                    tw['col2'] += 1
                    tw['col2_doubles'] += 1 if len(mods) == 2 else 0
            stats['paths'] += len(paths(m))
        assert not fallback, '%d seed(s): no map after 50 tries (the game would use the fixed map)' % fallback
        print('OK: %d maps checked (runs %d, notoriety %d%s). build tries avg %.2f max %d; %s; avg twists %.2f, avg paths %.1f' % (
            a.test, runs, a.notoriety, ', GENTLE' if rules.gentle else '', sum(tries) / len(tries), max(tries),
            {k: v for k, v in stats.items() if k.startswith('cols')}, stats['mods'] / a.test, stats['paths'] / a.test))
        for mid in (5, 6):
            k, t, r = retry[mid]
            print('   %d-column maps: %d, map_build tries avg %.3f, kind rolls per map avg %.2f' % (
                mid, k, t / max(1, k), r / max(1, k)))
        print('   fallback to the fixed map: %d of %d seeds' % (fallback, a.test))
        pc = lambda x, y: 100.0 * x / max(1, y)
        rate = pc(bt['built'], bt['tries'])
        before = BUILD_RATE_BEFORE[build_scenario(rules)]
        print('build: map_try_build success %.1f%% (%d of %d tries; before the bungalow %.1f%%, must stay >= %.1f%%)' % (
            rate, bt['built'], bt['tries'], before, before - 2))
        print('bungalow: %.1f%% of %d house stops from column 2 on (expect ~%d%% of the rolled ones%s); '
              'column 2: %.1f%% of %d' % (
                  pc(bung['bung'], bung['houses']), bung['houses'], round(BUNGALOW_SHARE * 100),
                  '; gentle column 2 ~50%' if rules.gentle else '', pc(bung['col2_bung'], bung['col2']), bung['col2']))
        if a.test >= 1000:
            assert rate >= before - 2, 'map_try_build success %.1f%% dropped more than 2 points below %.1f%%' % (rate, before)
            assert bung['bung'] > 0, 'no bungalow on %d maps' % a.test
            if rules.gentle:
                c2 = pc(bung['col2_bung'], bung['col2'])
                assert 35 <= c2 <= 65, 'gentle column 2: bungalow share %.1f%%, expected about 50%%' % c2
        print('twists: %.1f%% of %d eligible houses have one (expect ~%d%%); banes %.1f%% of singles (~50%%%s); '
              'doubles %.1f%% of houses at col >= %d (~15%%); column-2 doubles %d; bane houses %.1f%%' % (
                  pc(tw['twisted'], tw['houses']), tw['houses'], round(rules.chance * 100), pc(tw['single_banes'], tw['singles']),
                  '; fewer on the first runs: none in column 1' + ('-2' if rules.gentle else '') if (rules.first_run or rules.gentle) else '',
                  pc(tw['late_doubles'], tw['late']), rules.double_col, tw['col2_doubles'], pc(tw['bane_houses'], tw['houses'])))
        share = tw['twisted'] / max(1, tw['houses'])
        assert abs(share - rules.chance) < 0.05 or rules.first_run or rules.gentle or a.test < 200, \
            'twist share %.3f, expected about %.2f' % (share, rules.chance)
        if a.notoriety >= 1 and a.test >= 200:
            assert tw['col2_doubles'] > 0, 'N1+: no double twist in column 2'
        if a.notoriety == 0:
            assert tw['col2_doubles'] == 0, 'N0: double twist in column 2'
        print('big fish: %.1f%% of maps have one (expect ~%s); rooms %s; columns %s' % (
            pc(fish['maps'], a.test - fallback),
            '0 on first / gentle runs' if (rules.first_run or rules.gentle) else '55-60%',
            ', '.join('%s %d' % kv for kv in sorted(fish['rooms'].items())),
            ', '.join('%d: %d' % kv for kv in sorted(fish['cols'].items()))))
        if rules.first_run or rules.gentle:
            assert fish['maps'] == 0, 'big fish on a first / gentle run'
        elif a.test >= 500:
            fshare = fish['maps'] / max(1, a.test - fallback)
            assert 0.45 <= fshare <= BIGFISH_CHANCE + 0.03, 'big fish share %.3f' % fshare
        print('labels: %d map views along a robbed road; no overlap that 0.8 labels did not have; views with '
              'an overlap: %d (0.8 labels: %d)' % (lab['views'], lab['old'], lab['was']))
        oshare = pc(od['ordered'], od['houses'])
        print('orders: %.1f%% of %d eligible houses carry one (expect 45-55%%); avg bounty $%.0f; per room %s' % (
            oshare, od['houses'], od['bounty'] / max(1, od['ordered']),
            ', '.join('%s %.1f%%' % (r, pc(v[1], v[0])) for r, v in sorted(od['rooms'].items()))))
        for room in sorted(ORDER_ITEMS):
            tot = sum(v for (r, _), v in od['items'].items() if r == room)
            print('   %-12s %s' % (room, ', '.join('%s %.0f%%' % (nm, pc(od['items'].get((room, nm), 0), tot))
                                                  for nm, _, _ in ORDER_ITEMS[room])))
        assert 45 <= oshare <= 55, 'order share %.1f%% outside 45-55%%' % oshare
    for s in a.render:
        m, _ = build(s, a.first_run)
        check(m, a.first_run)
        out = os.path.join(a.out, 'map_seed%d.png' % s)
        trail = []
        here = a.at
        if here:      # walk a path to node `here` (first road that leads there)
            prev = {j: i for i in range(len(m)) for j in m[i]['next']}
            k = here
            while k != 0:
                trail.append((prev[k], k)); m[k]['done'] = True; k = prev[k]
        if a.ranks == 'trail':   # every house walked through so far (and where you stand) got a rank
            for k, (u, v) in enumerate(trail):
                if m[v]['kind'] == 'house':
                    m[v]['rank'] = 'SABCD'[(s + k) % 5]
        elif a.ranks:
            for part in a.ranks.split(','):
                k, r = part.split(':')
                m[int(k)]['rank'] = r; m[int(k)]['done'] = True
        hover = a.hover
        if a.hover_fish:
            hover = next((i for i, n in enumerate(m) if n.get('big_fish')), a.hover)
        overlaps = render(m, out, here=here, trail=trail, scouted=a.scouted, hover=hover, seed=s, goal=runs < TIP_RUNS,
                          picks=3 - (1 if a.notoriety >= 2 else 0), notoriety=a.notoriety)
        if overlaps:
            print('   WARNING: label panels overlap:', overlaps)
        print('saved', out, ' '.join('%d:%s%s%s%s' % (i, n['room'] or n['kind'], ('/' + '+'.join(n['mod'])) if n['mod'] else '',
                                                     ('[%s]' % n['order']) if n.get('order') else '',
                                                     ' FISH' if n.get('big_fish') else '') for i, n in enumerate(m)))
        if a.write_json:
            jpath = os.path.join(a.out, 'map_seed%d.json' % s)
            open(jpath, 'w').write(dump_json(m, here, trail, s) + '\n')
            back = load_dump(jpath)[0]
            assert [n['order'] for n in back] == [n['order'] for n in m], 'order lost in the JSON round trip'
            print('saved', jpath)
    if a.json:
        data, here, trail, seed = load_dump(a.json)
        out = os.path.join(a.out, 'map_json.png')
        overlaps = render(data, out, here=here, trail=trail, scouted=a.scouted, hover=a.hover, seed=seed)
        print('saved', out)
        if overlaps:
            print('   WARNING: label panels overlap:', overlaps)

if __name__ == '__main__':
    main()
