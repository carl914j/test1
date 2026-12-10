"""Reachability check for a 2.5D room (one built with o_world25), reusable for every house.

    python3 tools/reach.py <room> [<room> ...] [--project P] [--png out.png] [--step 8] [--mod key|bolts|key+bolts]
                           [--order NAME] [--floor]

--floor (floor talk and creaky boards, 1.0, scr_stealth): asserts that no two indoor o_floor25
  rectangles overlap (floor_kind_at takes the one drawn on top, so indoor floors must not stack),
  and lists every creaky board (o_decor25 kind "creak board") with the floor under it, asserting
  that it lies on wood / wood light (not on a rug), that the burglar's feet can stand on it, that
  it is not on a door, a doorway strip (32 px either side of a door or an open gap in a wall), a
  patrol point or under a wall's face, and that it is at least 24 px from every wall.
  Info: the share of the reachable feet positions on carpet / wood / tiles / snow / dirt, and per
  sleeper how many reachable positions a WALKING step is heard from now (floor radius) and before
  (always 120 px), with walls and shut doors halving the reach (stealth_npc_would_hear).

--order NAME (Fence Orders, map_order_items in scr_map): the room must have an o_item or o_safe
  named NAME. Prints its reachability like the other loot and its walking distance (px, along the
  8 px grid, ignoring how long the locks take) from the burglar's start. Fails (exit 1) when the
  room has no such item or it cannot be reached.

--mod applies a house twist (scr_map) to every room given, as house_mod_start does:
  key   - "Spare key": the locked door with the fewest pins (ties: smallest x, then y) is unlocked
          (house_mod_spare_key). Prints which door. The mansion gets it only from the Floor plan
          card (1.1, CASE THE MANSION): it must open the 2-pin master suite and leave the 4-pin vault.
  bolts - "Deadbolts": every locked door +1 pin (house_mod_deadbolts). Reachability is unchanged.
  key+bolts - the double twist, in house_mod_start's order (key first). A problem when no locked
          door is left to bolt (the bane would be empty): map_roll_double never rolls this pair
          there (the cottage, with its single locked door).

What it does (all numbers follow the GML code, see the notes in each function):
  * Rasterises what blocks the burglar's FEET (22 x 12 px box, o_player + style25_player_setup):
      - o_wall25 rectangles, o_prop25 foot boxes (catalog in scr_style25.gml), o_safe boxes,
      - static (non-blinking) o_laser25 beams: touching one sets the alarm off, so they count as walls,
      - shut doors (o_door25): an UNLOCKED door is NOT rasterised as blocked even though it is
        shut at the start - the burglar (and patrols) open it with E, so treating it as a wall
        would wrongly cut off the rooms behind it (cost 0 to pass). A LOCKED door is passable with
        a cost of 1 (picking it). Both kinds DO block reach lines (loot through a door).
      - the room's edges.
  * Flood-fills (0-1 Dijkstra) from the burglar's spawn on an 8 px grid of feet positions.
    Each reached position knows the fewest locked doors on the way.
  * Asserts that every o_item (pickup range 52 px from the feet centre), every o_safe and
    o_fusebox25, every hiding spot (wardrobe / cabinet, from below like the fuse box; at least one per
    house) (and in the hideout the o_board25 / o_stash25 stations) (use range 52 px, no wall between, fuse box only from below its wall) and the
    o_exit (feet box touching it) can be reached, that no o_item can be grabbed THROUGH a
    wall or shut door (the game has no wall check for o_item pickup; safes, doors and the fuse
    box use player_find_use / player_can_reach, which has one) from a spot that needs no more
    locked doors than the proper one (checked with a conservative 52 + 2 px range), and that every patrol segment of every o_npc25
    route is clear of walls, furniture and safes (people walk in straight lines, see
    stealth_patrol_step; doors are fine, they open them). Patrol points must not stand on a laser.
  * Info (not asserted): which targets stay reachable while avoiding the base vision cones of the
    talkers (they never move) - a readable safe route should exist for most loot.

Exit code 0 = every assertion passed. --png writes a debug image (reached feet centres in green,
locked-door-only areas in orange, blockers in grey, targets as circles).
"""
import sys, os, re, math, heapq
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from gmyy import _loadyy

S25 = 2
FEET_W, FEET_H = 22, 12
PICKUP = 52          # style25_player_setup: pickup_range = 52 (scr_style25), also the 2.5D use range of
                     # doors, safes and the fuse box in player_find_use (scr_doors)
VIEW_RANGE, VIEW_HALF = 300, 35   # scr_stealth macros (people's vision cone)
HIDE_KINDS = ('wardrobe', 'cabinet')   # catalog entries with hide = true (style25_catalog in scr_style25)


def load_catalog(P):
    """name -> (w, h, foot) in art pixels, parsed from style25_catalog()."""
    g = open(f'{P}/scripts/scr_style25/scr_style25.gml').read()
    cat = {}
    for m in re.finditer(r'(\w+):\s+style25_entry\((\w+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)', g):
        cat[m.group(1)] = (int(m.group(5)), int(m.group(6)), int(m.group(7)))
    return cat


def gm_round(v):
    """GameMaker's round(): halves go to the even number (like Python's)."""
    return round(v)


class RoomData:
    def __init__(self, P, name):
        self.P, self.name = P, name
        y = _loadyy(f'{P}/rooms/{name}/{name}.yy')
        self.W, self.H = y['roomSettings']['Width'], y['roomSettings']['Height']
        self.insts = []
        for L in y['layers']:
            for i in L.get('instances', []):
                pr = {p['propertyId']['name']: p['value'] for p in i.get('properties', [])}
                self.insts.append((i['objectId']['name'], i, pr))
        self.cat = load_catalog(P)

    def of(self, obj):
        return [(i, pr) for o, i, pr in self.insts if o == obj]


def rect(i):
    """spr_block is 32x32 with its origin at 0,0."""
    x1, y1 = i['x'], i['y']
    x2, y2 = x1 + 32 * i['scaleX'], y1 + 32 * i['scaleY']
    return min(x1, x2), min(y1, y2), max(x1, x2), max(y1, y2)


def prop_foot(i, pr, cat):
    """o_prop25's collision box after style25_prop_create (the foot of the art)."""
    x1, y1, x2, y2 = rect(i)
    key = pr.get('kind', 'sofa').strip().lower().replace(' ', '_')
    w, h, foot = cat.get(key, cat['table'])
    ax = gm_round((x1 + x2) / 2 / S25) * S25
    ay = gm_round(y2 / S25) * S25
    art_x1 = ax - (w // 2) * S25
    fw, fh = max(1, w - 2) * S25, max(1, foot) * S25
    return art_x1 + S25, ay - fh, art_x1 + S25 + fw, ay


def safe_rect(i):
    """o_safe uses spr_loot: 64x64, origin in the middle."""
    return (i['x'] - 32 * abs(i['scaleX']), i['y'] - 32 * abs(i['scaleY']),
            i['x'] + 32 * abs(i['scaleX']), i['y'] + 32 * abs(i['scaleY']))


def player_feet(i):
    """o_player Create makes a 28x28 box at x, y; style25_player_setup keeps its bottom middle."""
    cx, by = i['x'] + 14, i['y'] + 28
    return cx - 11, by - 12


def fill(mask, r, val=True):
    x1, y1, x2, y2 = [int(math.floor(v)) for v in r[:2]] + [int(math.ceil(v)) for v in r[2:]]
    mask[max(0, y1):max(0, y2), max(0, x1):max(0, x2)] = val


def spare_key_door(doors):
    """house_mod_spare_key: among the locked doors the fewest pins, then smallest x1, then y1.
    Returns its index in doors, or -1."""
    best = -1
    for k, d in enumerate(doors):
        if not d['locked']:
            continue
        if best < 0 or (d['pins'], d['rect'][0], d['rect'][1]) < (doors[best]['pins'], doors[best]['rect'][0], doors[best]['rect'][1]):
            best = k
    return best


def apply_mod(name, doors, mod, infos, problems):
    """Applies the twist `mod` ('key' / 'bolts' / None) to the doors list, like house_mod_start."""
    if mod == 'key+bolts':
        apply_mod(name, doors, 'key', infos, problems)
        if name != 'h_mansion' and not any(d['locked'] for d in doors):
            problems.append('--mod key+bolts: no locked door is left for the Deadbolts '
                            '(map_roll_double must not roll key + bolts here)')
            return
        apply_mod(name, doors, 'bolts', infos, problems)
    elif mod == 'key':
        k = spare_key_door(doors)
        if k < 0:
            problems.append('--mod key: no locked door to unlock (the Spare key twist must not roll here)')
            return
        d = doors[k]
        d['locked'] = False
        infos.append(f'--mod key: unlocked the door at x {d["rect"][0]:g}, y {d["rect"][1]:g} ({d["pins"]} pins)')
        if name == 'h_mansion':
            # 1.1: the map never rolls a twist for the mansion, but the Floor plan card (CASE THE
            # MANSION, scr_run) buys this one: it must open the 2-pin master suite, never the vault
            vault = [e for e in doors if e['locked'] and e['pins'] >= 4]
            if d['pins'] != 2 or not vault:
                problems.append('--mod key in the mansion: opened a %d-pin door; the vault (4 pins) must stay '
                                'locked' % d['pins'])
            else:
                infos.append('--mod key: the vault stays locked (%s pins)' % ', '.join(str(e['pins']) for e in vault))
    elif mod == 'bolts':
        n = 0
        for d in doors:
            if d['locked']:
                d['pins'] += 1
                n += 1
        infos.append(f'--mod bolts: {n} locked door(s) now have '
                     + ', '.join(str(d['pins']) for d in doors if d['locked']) + ' pins (and a bolt)')


# ------------------------------------------------------------ floor talk (--floor)
# floor_noise_at in scr_stealth: (radius, loud) of a walking footstep on each kind of floor
FLOOR_NOISE = {'carpet': (70, 0.15), 'wood': (120, 0.25), 'tile': (160, 0.30), 'snow': (100, 0.20), 'dirt': (110, 0.22)}
CREAK_PAD = 2          # scr_stealth: room px round a board's art that still count as on it
CREAK_WALL_GAP = 24    # a board at least this far from every wall (room px)
DOORWAY_STRIP = 32     # room px either side of a door / a gap in a wall that counts as the doorway


def floor_kind_of_style(st):
    """floor_kind_of_style (scr_stealth): the same string tests, in style25_floor_draw's order."""
    s = st.lower()
    if 'snow' in s: return 'snow'
    if 'dirt' in s: return 'dirt'
    if 'light' in s: return 'wood'
    if 'wood' in s: return 'wood'
    if 'carpet' in s or 'pattern' in s: return 'carpet'
    if 'tile' in s: return 'tile'
    return 'wood'


def floor_depth(st):
    """o_floor25 Create: indoor 60, dirt 64, snow 65."""
    s = st.lower()
    if 'snow' in s: return 65
    if 'dirt' in s: return 64
    return 60


def decor_art(i, pr, cat):
    """style25_prop_create's art rect (art_x1, art_y1, art_x2, art_y2) of an o_decor25 (hang = 0)."""
    x1, y1, x2, y2 = rect(i)
    key = pr.get('kind', 'rug').strip().lower().replace(' ', '_')
    w, h, foot = cat.get(key, cat['table'])
    ax = gm_round((x1 + x2) / 2 / S25) * S25
    ay = gm_round(y2 / S25) * S25
    ax1 = ax - (w // 2) * S25
    return (ax1, ay - h * S25, ax1 + w * S25, ay)


def load_flat(P):
    """Catalog kinds that lie flat on the floor (_cat.X.flat = true in style25_catalog)."""
    g = open(f'{P}/scripts/scr_style25/scr_style25.gml').read()
    return set(re.findall(r'_cat\.(\w+)\.flat\s*=\s*true', g))


def rect_gap(a, b):
    """Distance between two rectangles (0 when they touch or overlap)."""
    dx = max(0, max(a[0], b[0]) - min(a[2], b[2]))
    dy = max(0, max(a[1], b[1]) - min(a[3], b[3]))
    return math.hypot(dx, dy)


def overlaps(a, b):
    return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]


def doorway_strips(R):
    """Rectangles of every doorway: each o_door25 and each open gap (up to 256 px) between two
    walls in line, grown DOORWAY_STRIP px to both sides along the way through."""
    out = []
    for i, pr in R.of('o_door25'):
        x1, y1, x2, y2 = rect(i)
        if pr.get('vertical', 'False') == 'True' or (y2 - y1) > (x2 - x1):
            out.append(('door', (x1 - DOORWAY_STRIP, y1, x2 + DOORWAY_STRIP, y2)))
        else:
            out.append(('door', (x1, y1 - DOORWAY_STRIP, x2, y2 + DOORWAY_STRIP)))
    ws = [rect(i) for i, pr in R.of('o_wall25')]
    hs = [w for w in ws if (w[2] - w[0]) >= (w[3] - w[1])]

    def touched(lst, x, y):
        """Does a wall of lst run across the end point (x, y) of a gap? Then both ends of the gap
        meeting such walls make it a corridor crossing (a hallway passing a wall line), not a doorway."""
        return any(c[0] - 1 <= x <= c[2] + 1 and c[1] - 1 <= y <= c[3] + 1 for c in lst)
    vs = [w for w in ws if (w[2] - w[0]) < (w[3] - w[1])]
    for a in hs:
        for b in hs:
            if a is b or a[1] != b[1] or a[3] != b[3]: continue
            g = b[0] - a[2]
            if 0 < g <= 256 and not any(c is not a and c is not b and c[1] < a[3] and a[1] < c[3] and c[0] < b[0] and a[2] < c[2] for c in hs) \
                    and not (touched(vs, a[2], (a[1] + a[3]) / 2) and touched(vs, b[0], (a[1] + a[3]) / 2)):
                out.append(('gap', (a[2], a[1] - DOORWAY_STRIP, b[0], a[3] + DOORWAY_STRIP)))
    for a in vs:
        for b in vs:
            if a is b or a[0] != b[0] or a[2] != b[2]: continue
            g = b[1] - a[3]
            if 0 < g <= 256 and not any(c is not a and c is not b and c[0] < a[2] and a[0] < c[2] and c[1] < b[1] and a[3] < c[3] for c in vs) \
                    and not (touched(hs, (a[0] + a[2]) / 2, a[3]) and touched(hs, (a[0] + a[2]) / 2, b[1])):
                out.append(('gap', (a[0] - DOORWAY_STRIP, a[3], a[2] + DOORWAY_STRIP, b[1])))
    return out


def check(P, name, png=None, step=8, quiet=False, mod=None, order=None, floor=False):
    if mod in ('key', 'key+bolts') and name != 'h_mansion':
        # The Spare key makes the area behind one lock free. An item that can be grabbed through
        # a wall from that area was already grabbable that way once the lock was picked (the
        # base check skips it as "harder"): that is the room's layout, not the twist. So a
        # through-wall finding that only appears with the key is printed as a NOTE.
        base = set(p.split(':')[0] for p in check(P, name, None, step, quiet=True, order=order))
    else:
        base = None
    R = RoomData(P, name)
    W, H = int(R.W), int(R.H)
    walls = np.zeros((H, W), bool)       # walls only (o_wall25): block reach lines
    block = np.zeros((H, W), bool)       # everything that stops the feet
    door_id = np.full((H, W), -1, np.int32)
    lasers = np.zeros((H, W), bool)
    doors = []
    for i, pr in R.of('o_wall25'):
        fill(walls, rect(i))
    block |= walls
    for i, pr in R.of('o_prop25'):
        fill(block, prop_foot(i, pr, R.cat))
    for i, pr in R.of('o_safe'):
        fill(block, safe_rect(i))
    for i, pr in R.of('o_stash25'):          # the hideout's stash: solid (child of o_wall), spr_block rect
        fill(block, rect(i))
    for i, pr in R.of('o_laser25'):
        x1, y1, x2, y2 = rect(i)
        # the beam runs along the middle of the rectangle; widen it to 2 px so it rasterises
        if x2 - x1 >= y2 - y1:
            r = (x1, (y1 + y2) / 2 - 1, x2, (y1 + y2) / 2 + 1)
        else:
            r = ((x1 + x2) / 2 - 1, y1, (x1 + x2) / 2 + 1, y2)
        fill(lasers, r)
        if pr.get('blink', 'False') != 'True':
            fill(block, r)
    for i, pr in R.of('o_door25'):
        locked = pr.get('locked', 'False') == 'True'
        doors.append(dict(rect=rect(i), locked=locked, pins=int(float(pr.get('pins', 3)))))
        fill(door_id, rect(i), len(doors) - 1)

    # Summed-area tables so "does the feet box at (X, Y) touch anything" is O(1).
    def sat(m):
        s = np.zeros((H + 1, W + 1), np.int64)
        s[1:, 1:] = m.astype(np.int64).cumsum(0).cumsum(1)
        return s
    sb = sat(block)

    def box_sum(s, X, Y, w=FEET_W, h=FEET_H):
        if X < 0 or Y < 0 or X + w > W or Y + h > H:
            return 1
        return s[Y + h, X + w] - s[Y, X + w] - s[Y + h, X] + s[Y, X]

    pl = R.of('o_player')
    assert len(pl) == 1, f'{name}: needs exactly one o_player, found {len(pl)}'
    sx, sy = player_feet(pl[0][0])
    sx, sy = int(round(sx)), int(round(sy))
    ox, oy = sx % step, sy % step
    nx, ny = (W - ox) // step + 1, (H - oy) // step + 1

    def cell_door(X, Y):
        sub = door_id[max(0, Y):Y + FEET_H, max(0, X):X + FEET_W]
        ids = sub[sub >= 0]
        return int(ids[0]) if ids.size else -1

    INF = 1 << 30
    cost = np.full((ny, nx), INF, np.int32)
    free = np.zeros((ny, nx), bool)
    dcell = np.full((ny, nx), -1, np.int32)
    for gy in range(ny):
        for gx in range(nx):
            X, Y = ox + gx * step, oy + gy * step
            if box_sum(sb, X, Y) == 0:
                free[gy, gx] = True
                dcell[gy, gx] = cell_door(X, Y)
    g0 = ((sy - oy) // step, (sx - ox) // step)
    problems, infos = [], []
    apply_mod(name, doors, mod, infos, problems)   # --mod key / bolts (a house twist, scr_map)
    if not free[g0]:
        problems.append(f'spawn feet box at ({sx},{sy}) is inside something')
    cost[g0] = 0
    pq = [(0, g0)]
    while pq:
        c, (gy, gx) = heapq.heappop(pq)
        if c > cost[gy, gx]:
            continue
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny_, nx_ = gy + dy, gx + dx
            if 0 <= ny_ < ny and 0 <= nx_ < nx and free[ny_, nx_]:
                d = dcell[ny_, nx_]
                add = 1 if (d >= 0 and doors[d]['locked'] and d != dcell[gy, gx]) else 0
                if c + add < cost[ny_, nx_]:
                    cost[ny_, nx_] = c + add
                    heapq.heappush(pq, (c + add, (ny_, nx_)))
    reached = cost < INF
    # Walking distance (in grid steps) from the start over every free cell, locks ignored (--order)
    walk = np.full((ny, nx), -1, np.int32)
    walk[g0] = 0
    queue = [g0]
    head = 0
    while head < len(queue):
        gy, gx = queue[head]; head += 1
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = gy + dy, gx + dx
            if 0 <= a < ny and 0 <= b < nx and free[a, b] and walk[a, b] < 0:
                walk[a, b] = walk[gy, gx] + 1
                queue.append((a, b))
    gys, gxs = np.nonzero(reached)
    pcx = ox + gxs * step + FEET_W / 2      # feet centres of every reached position
    pcy = oy + gys * step + FEET_H / 2
    pcost = cost[gys, gxs]
    pwalk = walk[gys, gxs] * step       # walking distance of every reached position (px)
    order_found = []                    # --order: (label, ok mask, line_to) of every match

    def line_clear(mask, x1, y1, x2, y2):
        n = int(max(abs(x2 - x1), abs(y2 - y1))) + 1
        for k in range(n):
            t = k / max(1, n - 1)
            x, y = int(x1 + (x2 - x1) * t), int(y1 + (y2 - y1) * t)
            if 0 <= x < W and 0 <= y < H and mask[y, x]:
                return False
        return True

    shut = walls.copy()
    for d in doors:
        fill(shut, d['rect'])

    def best(ok_mask, label, line_to=None):
        idx = np.nonzero(ok_mask)[0]
        if line_to is not None:
            idx = [k for k in idx if line_clear(shut, pcx[k], pcy[k], *line_to(pcx[k], pcy[k]))]
        if len(idx) == 0:
            problems.append(f'{label}: NOT reachable')
            return None
        c = int(min(pcost[k] for k in idx))
        infos.append(f'{label}: ok' + (f' (behind {c} locked door{"s" if c > 1 else ""})' if c else ''))
        return c

    def through_wall(ok_mask, label, line_to, legit_cost):
        """Fail when the target can be used THROUGH a wall or shut door from a reached position.

        Only o_item pickup lacks a wall check (o_player takes the nearest o_item by distance).
        Safes, doors and the fuse box go through player_find_use / player_can_reach, which
        refuses a use with an o_wall25 or shut o_door25 on the line, so they need no such check.
        A level must not put an o_item within reach of a spot on the far side of a wall. ok_mask is the (wider, conservative) reach mask. It is only a problem
        when that spot is no harder to get to (fewer or equal locked doors) than the proper one.
        """
        worst = None
        for k in np.nonzero(ok_mask)[0]:
            if line_clear(shut, pcx[k], pcy[k], *line_to(pcx[k], pcy[k])):
                continue
            if legit_cost is not None and pcost[k] > legit_cost:
                continue
            if worst is None or pcost[k] < pcost[worst]:
                worst = k
        if worst is not None:
            problems.append(f'{label}: can be grabbed THROUGH a wall from feet centre '
                            f'({pcx[worst]:.0f},{pcy[worst]:.0f})'
                            + (f' (behind {pcost[worst]} locked doors, proper spot: {legit_cost})'
                               if legit_cost is not None else ''))

    targets = []
    for i, pr in R.of('o_item'):
        x1, y1, x2, y2 = rect(i)
        cx, cy = (x1 + x2) / 2, (y1 + y2) / 2
        targets.append((cx, cy))
        label = f"item {pr.get('item_name', 'Item')} ${pr.get('item_value', 100)} at ({cx:.0f},{cy:.0f})"
        dist = np.hypot(pcx - cx, pcy - cy)
        to_item = lambda px, py, cx=cx, cy=cy: (cx, cy)
        n_before = len(problems)
        c = best(dist < PICKUP - 2, label, line_to=to_item)
        if order is not None and pr.get('item_name', 'Item') == order:
            order_found.append((label, dist < PICKUP - 2, to_item))
        if len(problems) > n_before and (dist < PICKUP - 2).any():
            problems[-1] = f'{label}: only reachable THROUGH a wall or shut door'
        through_wall(dist < PICKUP + 2, label, to_item, c)
    for i, pr in R.of('o_safe'):
        a, b, c_, d = safe_rect(i)
        nxp, nyp = np.clip(pcx, a, c_), np.clip(pcy, b, d)
        targets.append(((a + c_) / 2, (b + d) / 2))
        label = f"safe {pr.get('item_name', '?')} ${pr.get('item_value', 1)}"
        dist = np.hypot(pcx - nxp, pcy - nyp)
        to_safe = lambda px, py, a=a, b=b, c_=c_, d=d: (min(max(px, a), c_ - 1) - np.sign(min(max(px, a), c_ - 1) - px),
                                                        min(max(py, b), d - 1) - np.sign(min(max(py, b), d - 1) - py))
        # Safes go through player_find_use / player_can_reach (no wall or shut door on the
        # line), which best() already models with line_to, so no through_wall check here.
        best(dist < PICKUP - 2, label, line_to=to_safe)
        if order is not None and pr.get('item_name', '?') == order:
            order_found.append((label, dist < PICKUP - 2, to_safe))
    for i, pr in R.of('o_fusebox25'):
        x1, y1, x2, y2 = rect(i)
        targets.append(((x1 + x2) / 2, y2))
        ok = (pcy > y2) & (np.hypot(pcx - np.clip(pcx, x1, x2), pcy - y2) < PICKUP - 2)
        best(ok, 'fuse box', line_to=lambda px, py, x1=x1, x2=x2, y2=y2: (min(max(px, x1), x2), y2))
    # Hiding spots (0.5, player_find_hide in scr_stealth): wardrobes and cabinets, used from the
    # floor in front of (below) their foot box, within reach, no wall or shut door in between.
    # Not in the hideout (nobody to hide from there).
    if name != 'hideout':
        n_hide = 0
        for i, pr in R.of('o_prop25'):
            key = pr.get('kind', 'sofa').strip().lower().replace(' ', '_')
            if key not in HIDE_KINDS or pr.get('no_hide', 'False') == 'True':
                continue
            n_hide += 1
            x1, y1, x2, y2 = prop_foot(i, pr, R.cat)
            ok = (pcy > y2) & (np.hypot(pcx - np.clip(pcx, x1, x2), pcy - y2) < PICKUP - 2)
            best(ok, f'hiding spot {key} at ({(x1 + x2) / 2:.0f},{y2:.0f})',
                 line_to=lambda px, py, x1=x1, x2=x2, y2=y2: (min(max(px, x1), x2), y2))
        if n_hide == 0:
            problems.append('no hiding spot (wardrobe / cabinet) in this house')
        else:
            infos.append(f'info: {n_hide} hiding spot{"s" if n_hide > 1 else ""}')
    for i, pr in R.of('o_board25'):          # the hideout's planning board: used like the fuse box
        x1, y1, x2, y2 = rect(i)
        targets.append(((x1 + x2) / 2, y2))
        ok = (pcy > y2) & (np.hypot(pcx - np.clip(pcx, x1, x2), pcy - y2) < PICKUP - 2)
        best(ok, 'planning board', line_to=lambda px, py, x1=x1, x2=x2, y2=y2: (min(max(px, x1), x2), y2))
    for i, pr in R.of('o_stash25'):          # the hideout's stash: used like a safe (player_find_use)
        a, b, c_, d = rect(i)
        nxp, nyp = np.clip(pcx, a, c_), np.clip(pcy, b, d)
        targets.append(((a + c_) / 2, (b + d) / 2))
        dist = np.hypot(pcx - nxp, pcy - nyp)
        best(dist < PICKUP - 2, 'stash', line_to=lambda px, py, a=a, b=b, c_=c_, d=d: (
            min(max(px, a), c_ - 1) - np.sign(min(max(px, a), c_ - 1) - px),
            min(max(py, b), d - 1) - np.sign(min(max(py, b), d - 1) - py)))
    for i, pr in R.of('o_exit'):
        x1, y1, x2, y2 = rect(i)
        fx1, fy1 = pcx - FEET_W / 2, pcy - FEET_H / 2
        ok = (fx1 < x2) & (fx1 + FEET_W > x1) & (fy1 < y2) & (fy1 + FEET_H > y1)
        best(ok, f'exit at ({x1:.0f},{y1:.0f})')
    if not R.of('o_exit'):
        problems.append('no o_exit')
    for k, d in enumerate(doors):
        x1, y1, x2, y2 = d['rect']
        near = np.hypot(pcx - np.clip(pcx, x1, x2), pcy - np.clip(pcy, y1, y2)) < PICKUP - 2
        if not near.any():
            problems.append(f'door at ({x1:.0f},{y1:.0f}) cannot be reached')

    # --order NAME: the ordered item must exist and be reachable; how far is it to walk?
    if order is not None:
        if not order_found:
            problems.append(f'order {order!r}: no o_item or o_safe named so in this room')
        for label, ok, line_to in order_found:
            idx = [k for k in np.nonzero(ok)[0] if line_clear(shut, pcx[k], pcy[k], *line_to(pcx[k], pcy[k]))]
            if not idx:
                problems.append(f'order {order!r}: {label} NOT reachable')
                continue
            k = min(idx, key=lambda k: (pcost[k], pwalk[k]))
            infos.append(f'ORDER {order!r}: {label}: reachable, walk {int(pwalk[k])} px from the start'
                         + (f', behind {int(pcost[k])} locked door{"s" if pcost[k] > 1 else ""}' if pcost[k] else ''))

    # People: patrol segments clear of walls/furniture/safes, nobody standing inside a wall.
    hard = walls.copy()
    hard |= block & ~lasers   # block minus beams = walls + props + safes
    sh = sat(hard)
    sl = sat(lasers)
    for i, pr in R.of('o_npc25'):
        x1, y1, x2, y2 = rect(i)
        fx, fy = (x1 + x2) / 2, y2   # feet: bottom middle of the block
        kind = pr.get('kind', 'sleeper').strip().lower()
        if kind == 'patrol':
            pts = []
            for part in pr.get('route', '').split(';'):
                nums = [n for n in part.split(',') if n.strip()]
                if len(nums) >= 2:
                    pts.append((float(nums[0]), float(nums[1])))
            if len(pts) < 2:
                problems.append(f'patrol at ({fx:.0f},{fy:.0f}): route needs 2+ points')
                continue
            for a in range(len(pts)):
                (ax, ay), (bx, by) = pts[a], pts[(a + 1) % len(pts)]
                n = int(max(abs(bx - ax), abs(by - ay))) + 1
                bad = False
                for t in range(n):
                    cx = ax + (bx - ax) * t / max(1, n - 1)
                    cy = ay + (by - ay) * t / max(1, n - 1)
                    X, Y = int(round(cx - FEET_W / 2)), int(round(cy - FEET_H / 2))
                    if box_sum(sh, X, Y) != 0:
                        problems.append(f'patrol segment ({ax:.0f},{ay:.0f})->({bx:.0f},{by:.0f}) hits a wall/furniture near ({cx:.0f},{cy:.0f})')
                        bad = True
                        break
                if not bad:
                    infos.append(f'patrol segment ({ax:.0f},{ay:.0f})->({bx:.0f},{by:.0f}): clear')
            for (ax, ay) in pts:
                if box_sum(sl, int(ax - FEET_W / 2), int(ay - FEET_H / 2)) != 0:
                    problems.append(f'patrol point ({ax:.0f},{ay:.0f}) stands on a laser')
        else:
            X, Y = int(round(fx - FEET_W / 2)), int(round(fy - FEET_H))
            if box_sum(sh, X, Y) != 0 and kind != 'sleeper':
                problems.append(f'{kind} at ({fx:.0f},{fy:.0f}) stands inside a wall or furniture')

    # Info: what stays reachable while keeping out of the talkers' base cones (no glances).
    talkers = []
    ang = {'down': 270, 'up': 90, 'left': 180, 'right': 0}
    for i, pr in R.of('o_npc25'):
        if pr.get('kind', 'sleeper').strip().lower() == 'talker':
            x1, y1, x2, y2 = rect(i)
            talkers.append(((x1 + x2) / 2, y2 - FEET_H / 2, ang.get(pr.get('facing', 'down').strip().lower(), 270)))
    if talkers:
        see = hard  # walls and furniture block sight (stealth_line_blocked uses o_wall: walls, props, doors, safes)
        seen = np.zeros(len(pcx), bool)
        for k in range(len(pcx)):
            for (tx, ty, ta) in talkers:
                dist = math.hypot(pcx[k] - tx, pcy[k] - ty)
                if dist > VIEW_RANGE:
                    continue
                a = math.degrees(math.atan2(-(pcy[k] - ty), pcx[k] - tx))
                if abs((a - ta + 180) % 360 - 180) > VIEW_HALF:
                    continue
                if line_clear(see | shut, tx, ty, pcx[k], pcy[k]) or dist < 4:
                    seen[k] = True
                    break
        # flood again over unseen reached cells only
        ok_cells = np.zeros((ny, nx), bool)
        ok_cells[gys[~seen], gxs[~seen]] = True
        vis = np.zeros((ny, nx), bool)
        stack = [g0] if ok_cells[g0] else []
        while stack:
            gy, gx = stack.pop()
            if vis[gy, gx]:
                continue
            vis[gy, gx] = True
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                a, b = gy + dy, gx + dx
                if 0 <= a < ny and 0 <= b < nx and ok_cells[a, b] and not vis[a, b]:
                    stack.append((a, b))
        sel = vis[gys, gxs]
        hidden_ok = 0
        for (cx, cy) in targets:
            if (np.hypot(pcx[sel] - cx, pcy[sel] - cy) < PICKUP + 8).any():
                hidden_ok += 1
        infos.append(f'info: {hidden_ok}/{len(targets)} targets reachable without crossing a talker\'s base cone')

    if floor:
        floor_checks(R, name, pcx, pcy, shut, problems, infos, line_clear)

    if png:
        from PIL import Image
        img = np.zeros((H, W, 3), np.uint8)
        img[:] = (30, 30, 40)
        img[block] = (120, 120, 120)
        img[lasers] = (255, 40, 40)
        img[door_id >= 0] = (150, 90, 40)
        for k in range(len(pcx)):
            x, y = int(pcx[k]), int(pcy[k])
            img[max(0, y - 2):y + 2, max(0, x - 2):x + 2] = (60, 200, 90) if pcost[k] == 0 else (240, 150, 40)
        im = Image.fromarray(img)
        from PIL import ImageDraw
        dr = ImageDraw.Draw(im)
        for (cx, cy) in targets:
            dr.ellipse([cx - PICKUP, cy - PICKUP, cx + PICKUP, cy + PICKUP], outline=(255, 214, 74))
        im.save(png)

    if base is not None:
        for p in list(problems):
            if 'THROUGH a wall from' in p and p.split(':')[0] not in base:
                problems.remove(p)
                infos.append('NOTE (room layout, not the twist: also true once this lock is picked) ' + p)
    if not quiet:
        print(f'== {name} ({W}x{H}, step {step}px): {int(reached.sum())} feet positions reached')
        for s in infos:
            print('   ' + s)
        for s in problems:
            print('   FAIL ' + s)
        print(f'   {"OK" if not problems else "FAILED"}')
    return problems


def floor_checks(R, name, pcx, pcy, shut, problems, infos, line_clear):
    """--floor: see the docstring at the top."""
    floors = []
    for i, pr in R.of('o_floor25'):
        st = pr.get('style', 'wood')
        floors.append((rect(i), st, floor_depth(st)))
    indoor = [f for f in floors if f[2] == 60]
    for a in range(len(indoor)):
        for b in range(a + 1, len(indoor)):
            if overlaps(indoor[a][0], indoor[b][0]):
                problems.append(f'indoor floors overlap: {indoor[a][1]} {indoor[a][0]} / {indoor[b][1]} {indoor[b][0]}')
    flat = load_flat(R.P)
    rugs = []
    boards = []
    for i, pr in R.of('o_decor25'):
        key = pr.get('kind', 'rug').strip().lower().replace(' ', '_')
        if key in flat and key.startswith('rug'):
            rugs.append(decor_art(i, pr, R.cat))
        if key == 'creak_board':
            boards.append(decor_art(i, pr, R.cat))

    def style_at(x, y):
        best, st = 1 << 30, ''
        for r_, s_, d_ in floors:
            if d_ < best and r_[0] <= x < r_[2] and r_[1] <= y < r_[3]:
                best, st = d_, s_
        return st

    def kind_at(x, y):
        """floor_kind_at (scr_stealth): a rug, else the top floor, else wood."""
        for a in rugs:
            if a[0] <= x < a[2] and a[1] <= y < a[3]:
                return 'carpet'
        st = style_at(x, y)
        return floor_kind_of_style(st) if st else 'wood'

    kinds = [kind_at(x, y) for x, y in zip(pcx, pcy)]
    n = max(1, len(kinds))
    share = ', '.join(f'{k} {100 * kinds.count(k) / n:.0f}%' for k in ('carpet', 'wood', 'tile', 'snow', 'dirt') if kinds.count(k))
    infos.append(f'floor: reachable feet positions on {share}')

    # Creaky boards
    walls = [rect(i) for i, pr in R.of('o_wall25')]
    strips = doorway_strips(R)
    pts = []
    for i, pr in R.of('o_npc25'):
        if pr.get('kind', 'sleeper').strip().lower() == 'patrol':
            for part in pr.get('route', '').split(';'):
                nums = [v for v in part.split(',') if v.strip()]
                if len(nums) >= 2:
                    pts.append((float(nums[0]), float(nums[1])))
    listeners = [(px, py - FEET_H / 2, f'patrol point ({px:.0f},{py:.0f})') for (px, py) in pts]
    for i, pr in R.of('o_npc25'):
        kd = pr.get('kind', 'sleeper').strip().lower()
        if kd != 'patrol':
            x1, y1, x2, y2 = rect(i)
            listeners.append(((x1 + x2) / 2, y2 - FEET_H / 2, f'{kd} ({(x1 + x2) / 2:.0f},{y2:.0f})'))
    if name not in ('hideout', 'test25') and not (2 <= len(boards) <= 4):
        problems.append(f'{len(boards)} creaky boards (a house has 2 to 4)')
    for b in boards:
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        label = f'creak board at ({cx:.0f},{b[3]:.0f})'
        sts = {style_at(x, y) for x in (b[0], cx, b[2] - 1) for y in (b[1], b[3] - 1)}
        ks = {kind_at(x, y) for x in (b[0], cx, b[2] - 1) for y in (b[1], b[3] - 1)}
        heard = []
        for (lx, ly, who) in listeners:
            d = math.hypot(cx - lx, cy - ly)
            k = 0.5 if not line_clear(shut, cx, cy, lx, ly) else 1
            if d < 140 * k:
                heard.append(f'{who} ({d:.0f} px{", through a wall" if k < 1 else ""}{", also sneaking" if d < 100 * k else ""})')
        infos.append(f'{label}: on {" / ".join(sorted(sts))}; a walking creak reaches: '
                     + (', '.join(heard) if heard else 'nobody standing still (people walking by)'))
        if ks != {'wood'} or not all('wood' in s_.lower() for s_ in sts):
            problems.append(f'{label}: not (only) on a wood / wood light floor: {sorted(sts)} {sorted(ks)}')
        g = (b[0] - CREAK_PAD, b[1] - CREAK_PAD, b[2] + CREAK_PAD, b[3] + CREAK_PAD)
        on = (pcx >= g[0]) & (pcx < g[2]) & (pcy >= g[1]) & (pcy < g[3])
        if not on.any():
            problems.append(f'{label}: the burglar\'s feet never reach it')
        for kind, s_ in strips:
            if overlaps(b, s_):
                problems.append(f'{label}: on a doorway ({kind} strip {tuple(round(v) for v in s_)})')
        for w in walls:
            d = rect_gap(b, w)
            if d < CREAK_WALL_GAP:
                problems.append(f'{label}: only {d:.0f} px from the wall {tuple(round(v) for v in w)}')
            face = (w[0], w[1] - 96, w[2], w[1])   # the wall's face is drawn 96 px up over the floor
            if overlaps(b, face):
                problems.append(f'{label}: hidden under the face of the wall {tuple(round(v) for v in w)}')
        for (px, py) in pts:
            fb = (px - FEET_W / 2, py - FEET_H / 2, px + FEET_W / 2, py + FEET_H / 2)
            if rect_gap(b, fb) < 8:
                problems.append(f'{label}: on the patrol point ({px:.0f},{py:.0f})')
        for i, pr in R.of('o_item'):
            if overlaps(b, rect(i)):
                problems.append(f'{label}: under loot at {rect(i)[:2]}')

    # Sleepers: where a walking step is heard now (floor radius) vs before (120 everywhere)
    for i, pr in R.of('o_npc25'):
        if pr.get('kind', 'sleeper').strip().lower() != 'sleeper':
            continue
        x1, y1, x2, y2 = rect(i)
        ex, ey = (x1 + x2) / 2, y2 - FEET_H / 2
        now = before = 0
        for k in range(len(pcx)):
            d = math.hypot(pcx[k] - ex, pcy[k] - ey)
            if d >= 160:
                continue
            half = not line_clear(shut, pcx[k], pcy[k], ex, ey)
            r_now = FLOOR_NOISE[kinds[k]][0] * (0.5 if half else 1)
            r_old = 120 * (0.5 if half else 1)
            now += d < r_now
            before += d < r_old
        infos.append(f'sleeper at ({ex:.0f},{y2:.0f}) on {kind_at(ex, ey)}: a walking step is heard from '
                     f'{now} reachable positions (before: {before})')


if __name__ == '__main__':
    args = sys.argv[1:]
    P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the project folder
    png, step = None, 8
    if '--project' in args:
        k = args.index('--project'); P = args[k + 1]; del args[k:k + 2]
    if '--png' in args:
        k = args.index('--png'); png = args[k + 1]; del args[k:k + 2]
    if '--step' in args:
        k = args.index('--step'); step = int(args[k + 1]); del args[k:k + 2]
    mod = None
    if '--mod' in args:
        k = args.index('--mod'); mod = args[k + 1]; del args[k:k + 2]
        if mod not in ('key', 'bolts', 'key+bolts'):
            sys.exit('--mod must be key, bolts or key+bolts')
    floor = '--floor' in args
    if floor:
        args.remove('--floor')
    order = None
    if '--order' in args:
        k = args.index('--order'); order = args[k + 1]; del args[k:k + 2]
    bad = 0
    for n in args:
        out = png if (png and len(args) == 1) else (png.replace('.png', f'_{n}.png') if png else None)
        bad += len(check(P, n, out, step, mod=mod, order=order, floor=floor))
    sys.exit(1 if bad else 0)
