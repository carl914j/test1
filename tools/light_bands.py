"""How much of a 2.5D room's floor is in each light band of the shadow gem (HUD, o_stealth25).

    python3 tools/light_bands.py [<room> ...] [--png out.png] [--project P] [--lamps-off]

With no room, all the houses are measured: test25 h_cottage h_bungalow h_townhouse h_apartment h_mansion.

What it does (all numbers follow the GML code):
  * The walkable floor: every 8 px feet position the burglar can reach from his spawn (the same
    blockers as tools/reach.py: walls, furniture feet, safes, static lasers; every door counts as
    open). The light is read at the feet box centre, like stealth_see_rate (box_cx / box_cy).
  * The light there, a copy of style25_light_at (scr_style25), at the start of the house:
      - base 0.283 on an indoor floor (o_floor25 that is not snow / dirt), else 0.177, both
        x style25_ambient_k(darkness) = (1 - darkness) / 0.25,
      - every light: lamps and fires of o_prop25 / o_decor25 (catalog .light, made by
        style25_prop_create) and o_light25 placed in the room: style25_falloff(d / (radius x 2))
        x intensity x (r + g + b) / 765 of its colour (flicker ignored),
      - lit outside windows (warm patch under them) and moonlight under inner windows,
      - lasers are skipped (they blink and are thin).
    Daylight rooms (o_world25 night = False) are 1 everywhere.
  * The bands (stealth_light_band in scr_stealth): DARK < 0.22, DIM < 0.35, LIT < 0.55, BRIGHT.
Prints the share of floor in each band and the median light; a WARNING (not a failure) when
DARK + DIM is less than 25 % of a room's floor. --png writes a band overlay of the (last) room:
floor points tinted blue (DARK), mauve (DIM), gold (LIT) and orange (BRIGHT), blockers grey.
--lamps-off (0.9, lamp switches in scr_security): also measures every room with all its
switchable lamps switched off (intensity 0): floor lamps, table lamps and wall sconces whose
light is electric (colour not "fire") and does not flicker - the same rule as lamp_switchable.
Prints a second 'lamps off' table and the LIT + BRIGHT share before and after per room.
Needs numpy (and pillow for --png).
"""
import sys, os, re, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from reach import RoomData, rect, prop_foot, safe_rect, player_feet, fill, FEET_W, FEET_H, S25

ROOMS = ['test25', 'h_cottage', 'h_bungalow', 'h_townhouse', 'h_apartment', 'h_mansion']
BANDS = [(0.22, 'DARK'), (0.35, 'DIM'), (0.55, 'LIT'), (9.0, 'BRIGHT')]   # LIGHT_BAND_* in scr_stealth
COLS = {'warm': (255, 176, 96), 'fire': (255, 150, 64), 'cool': (120, 150, 230),
        'tv': (110, 150, 255), 'white': (255, 236, 200)}   # style25_light_colour
TINTS = [(70, 110, 230), (150, 100, 160), (255, 214, 74), (255, 146, 44)]
STEP = 8
LAMP_KINDS = ('floor_lamp', 'table_lamp', 'wall_sconce')   # lamp_switchable (scr_security)


def falloff(t):
    """style25_falloff (scr_night25)."""
    t = np.asarray(t, dtype=np.float64)
    return 0.6 * np.maximum(0, 1 - t) ** 2 + 0.4 * np.maximum(0, 1 - t / 0.35) ** 2


def is_siding(style):
    """style25_is_siding (scr_night25): every style that is not an inner wall paper."""
    s = style.lower()
    for word in ('olive', 'green', 'panel', 'orange', 'stripe', 'brick', 'tile'):
        if word in s:
            return False
    return True


def load_lights(P):
    """kind -> (x offset, height, radius, colour, light_k) from style25_catalog (scr_style25)."""
    g = open(f'{P}/scripts/scr_style25/scr_style25.gml').read()
    lights, hang, light_k, size = {}, {}, {}, {}
    for m in re.finditer(r'(\w+):\s+style25_entry\((\w+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)', g):
        size[m.group(1)] = (int(m.group(5)), int(m.group(6)))
    for m in re.finditer(r'_cat\.(\w+)\.light\s*=\s*\[(-?\d+),\s*(\d+),\s*(\d+),\s*"(\w+)",\s*(\w+)\]', g):
        lights[m.group(1)] = (int(m.group(2)), int(m.group(3)), int(m.group(4)), m.group(5))
        FLICKER[m.group(1)] = m.group(6) == 'true'
    for m in re.finditer(r'_cat\.(\w+)\.hang\s*=\s*(\d+)', g):
        hang[m.group(1)] = int(m.group(2))
    for m in re.finditer(r'_cat\.(\w+)\.light_k\s*=\s*([\d.]+)', g):
        light_k[m.group(1)] = float(m.group(2))
    return lights, hang, light_k, size


FLICKER = {}   # kind -> flickers (filled by load_lights)


def lamp_switchable(key, cat_l):
    """lamp_switchable (scr_security): a floor lamp, table lamp or wall sconce whose light runs
    on the mains (style25_prop_create: colour != "fire") and does not flicker."""
    return key in LAMP_KINDS and key in cat_l and cat_l[key][3] != 'fire' and not FLICKER.get(key, False)


def room_lamps(R, P):
    """Every switchable lamp as (kind, pool x, pool y, reach, strength, prop rect, object)."""
    return [l for l in room_lights(R, P, with_info=True) if l[0] is not None]


def room_lights(R, P, lamps_off=False, with_info=False):
    """Every light of the room as (x, y, reach in room px, strength). lamps_off: switchable lamps
    count as intensity 0 (left out). with_info: (switchable kind or None, x, y, reach, strength,
    placed rect, object name) instead."""
    cat_l, cat_hang, cat_k, cat_size = load_lights(P)
    out = []
    for obj in ('o_prop25', 'o_decor25'):
        for i, pr in R.of(obj):
            key = pr.get('kind', 'sofa' if obj == 'o_prop25' else 'rug').strip().lower().replace(' ', '_')
            if key not in cat_l or key not in cat_size:
                continue
            ox, oh, rad, col = cat_l[key]
            w, h = cat_size[key]
            x1, y1, x2, y2 = rect(i)
            flip = pr.get('flip', 'False') == 'True'
            ax = round((x1 + x2) / 2 / S25) * S25
            ay = round(y2 / S25) * S25
            art_x1 = ax - (w // 2) * S25
            art_x2 = art_x1 + w * S25
            lx = (art_x1 + art_x2) / 2 + (-ox if flip else ox) * S25
            pool = ay - min(oh, 6) * S25
            if cat_hang.get(key, 0) > 0:
                pool = ay + 6 * S25
            c = COLS.get(col, COLS['warm'])
            switch = lamp_switchable(key, cat_l)
            if lamps_off and switch:
                continue
            if with_info:
                out.append((key if switch else None, lx, pool, rad * S25, cat_k.get(key, 1.0) * sum(c) / 765,
                            (x1, y1, x2, y2), obj))
            else:
                out.append((lx, pool, rad * S25, cat_k.get(key, 1.0) * sum(c) / 765))
    for i, pr in R.of('o_light25'):
        c = COLS.get(pr.get('colour', 'warm').lower(), COLS['warm'])
        if with_info:
            out.append((None, i['x'], i['y'], float(pr.get('radius', 80)) * S25,
                        float(pr.get('intensity', 1)) * sum(c) / 765, None, 'o_light25'))
        else:
            out.append((i['x'], i['y'], float(pr.get('radius', 80)) * S25,
                        float(pr.get('intensity', 1)) * sum(c) / 765))
    return out


def light_map(R, P, xs, ys, lamps_off=False, skip=None):
    """style25_light_at for every point (xs, ys arrays). Returns (light, night?).
    lamps_off: every switchable lamp off. skip: (x, y) of one lamp pool to leave out."""
    world = R.of('o_world25')
    night = True
    dark = 0.75
    if world:
        pr = world[0][1]
        night = pr.get('night', 'True') == 'True'
        dark = float(pr.get('darkness', 0.75))
    if not night:
        return np.ones_like(xs, dtype=np.float64), False
    k = (1 - min(max(dark, 0), 1)) / 0.25
    indoor = np.zeros(xs.shape, bool)
    for i, pr in R.of('o_floor25'):
        st = pr.get('style', 'wood').lower()
        if 'snow' in st or 'dirt' in st:
            continue
        x1, y1, x2, y2 = rect(i)
        indoor |= (xs >= x1) & (xs < x2) & (ys >= y1) & (ys < y2)
    light = np.where(indoor, 0.283, 0.177) * k
    for lx, ly, reach, strength in room_lights(R, P, lamps_off):
        if skip is not None and (lx, ly) == skip:
            continue
        d = np.hypot(xs - lx, ys - ly)
        light += np.where(d < reach, falloff(d / reach) * strength, 0)
    for i, pr in R.of('o_wall25'):
        n = int(round(float(pr.get('windows', 0))))
        if n <= 0:
            continue
        x1, y1, x2, y2 = rect(i)
        outdoor = is_siding(pr.get('style', 'siding'))
        for j in range(n):
            wx = round((x1 + (x2 - x1) * (j + 0.5) / n) / S25) * S25
            if outdoor:   # power on at the start of a house
                ex = (xs - wx) / (22 * S25)
                ey = (ys - (y2 + 10 * S25)) / (10 * S25)
                light += falloff(np.sqrt(ex * ex + ey * ey)) * 0.45 * 0.67
            else:
                light += falloff(np.hypot(xs - wx, ys - y2) / (36 * S25)) * 0.18 * 0.65
    return np.clip(light, 0, 1), True


def walkable(R):
    """Feet positions (8 px grid) reachable from the spawn, every door open. Returns the feet
    centres (xs, ys) and the blocker mask."""
    W, H = int(R.W), int(R.H)
    block = np.zeros((H, W), bool)
    for i, pr in R.of('o_wall25'):
        fill(block, rect(i))
    for i, pr in R.of('o_prop25'):
        fill(block, prop_foot(i, pr, R.cat))
    for i, pr in R.of('o_safe'):
        fill(block, safe_rect(i))
    for i, pr in R.of('o_stash25'):
        fill(block, rect(i))
    for i, pr in R.of('o_laser25'):
        if pr.get('blink', 'False') == 'True':
            continue
        x1, y1, x2, y2 = rect(i)
        if x2 - x1 >= y2 - y1:
            fill(block, (x1, (y1 + y2) / 2 - 1, x2, (y1 + y2) / 2 + 1))
        else:
            fill(block, ((x1 + x2) / 2 - 1, y1, (x1 + x2) / 2 + 1, y2))
    s = np.zeros((H + 1, W + 1), np.int64)
    s[1:, 1:] = block.astype(np.int64).cumsum(0).cumsum(1)
    pl = R.of('o_player')
    sx, sy = player_feet(pl[0][0]) if pl else (W // 2, H // 2)
    sx, sy = int(round(sx)), int(round(sy))
    ox, oy = sx % STEP, sy % STEP
    nx, ny = (W - ox) // STEP + 1, (H - oy) // STEP + 1
    free = np.zeros((ny, nx), bool)
    for gy in range(ny):
        for gx in range(nx):
            X, Y = ox + gx * STEP, oy + gy * STEP
            if X >= 0 and Y >= 0 and X + FEET_W <= W and Y + FEET_H <= H:
                free[gy, gx] = (s[Y + FEET_H, X + FEET_W] - s[Y, X + FEET_W] - s[Y + FEET_H, X] + s[Y, X]) == 0
    seen = np.zeros_like(free)
    g0 = ((sy - oy) // STEP, (sx - ox) // STEP)
    todo = [g0] if free[g0] else []
    if todo:
        seen[g0] = True
    while todo:
        gy, gx = todo.pop()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = gy + dy, gx + dx
            if 0 <= a < ny and 0 <= b < nx and free[a, b] and not seen[a, b]:
                seen[a, b] = True
                todo.append((a, b))
    gys, gxs = np.nonzero(seen)
    return ox + gxs * STEP + FEET_W / 2, oy + gys * STEP + FEET_H / 2, block


def band_of(light):
    band = np.full(light.shape, 3)
    for b in (2, 1, 0):
        band[light < BANDS[b][0]] = b
    return band


def measure(P, name, png=None, lamps_off=False):
    """Prints the band shares of one room. Returns (shares, shares with the lamps off or None,
    number of switchable lamps)."""
    R = RoomData(P, name)
    xs, ys, block = walkable(R)
    if len(xs) == 0:
        print(f'{name:12s} no walkable floor found (no o_player?)')
        return None
    light, night = light_map(R, P, xs, ys, lamps_off)
    band = band_of(light)
    shares = [float((band == b).mean()) * 100 for b in range(4)]
    line = '  '.join(f'{BANDS[b][1]:6s} {shares[b]:5.1f}%' for b in range(4))
    print(f'{name:12s} {len(xs):6d} pts  {line}   median {float(np.median(light)):.3f}'
          f'  max {float(light.max()):.3f}' + ('' if night else '  (daylight)'))
    if shares[0] + shares[1] < 25:
        print(f'  WARNING: {name}: only {shares[0] + shares[1]:.1f}% of the floor is DARK or DIM')
    result = (shares, len(room_lamps(R, P)))
    if png:
        from PIL import Image
        W, H = int(R.W), int(R.H)
        img = np.zeros((H, W, 3), np.uint8)
        img[:] = (16, 14, 20)
        img[block] = (70, 70, 76)
        for x, y, b in zip(xs, ys, band):
            x0, y0 = int(x - STEP / 2), int(y - STEP / 2)
            img[max(0, y0):y0 + STEP, max(0, x0):x0 + STEP] = TINTS[b]
        Image.fromarray(img).save(png)
        print(f'  saved {png}')
    return result


def main():
    args = sys.argv[1:]
    png = None
    P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if '--png' in args:
        k = args.index('--png')
        png = args[k + 1]
        del args[k:k + 2]
    if '--project' in args:
        k = args.index('--project')
        P = args[k + 1]
        del args[k:k + 2]
    lamps_off = False
    if '--lamps-off' in args:
        lamps_off = True
        args.remove('--lamps-off')
    rooms = args or ROOMS
    print('share of the walkable floor (8 px grid) in each light band '
          '(DARK <0.22, DIM <0.35, LIT <0.55, BRIGHT)')
    before = {}
    for k, name in enumerate(rooms):
        before[name] = measure(P, name, png if k == len(rooms) - 1 and not lamps_off else None)
    if not lamps_off:
        return
    print()
    print('lamps off: every switchable lamp (floor lamp, table lamp, wall sconce on the mains) at intensity 0')
    after = {}
    for k, name in enumerate(rooms):
        after[name] = measure(P, name, png if k == len(rooms) - 1 else None, lamps_off=True)
    print()
    print(f'{"room":12s} {"lamps":>5s}  {"LIT+BRIGHT before":>17s}  {"after":>6s}  {"drop":>6s}')
    for name in rooms:
        if before[name] is None or after[name] is None:
            continue
        (b, n), (a, _) = before[name], after[name]
        lb, la = b[2] + b[3], a[2] + a[3]
        drop = (lb - la) / lb * 100 if lb > 0 else 0.0
        print(f'{name:12s} {n:5d}  {lb:16.1f}%  {la:5.1f}%  {drop:5.1f}%')


if __name__ == '__main__':
    main()
