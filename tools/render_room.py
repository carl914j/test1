# Renders a 2.5D GameMaker room (one with o_world25) to PNG, following scr_style25's drawing rules.
# usage (from the project folder): python3 tools/render_room.py <project root, usually .> <room name> <out.png> [--night] [--view x,y]
# Approximate: it reimplements floors, walls, props/decor (catalog parsed from scr_style25.gml),
# lights, items and the player. Any OTHER object is drawn as a labelled box of its instance rect,
# so new objects still show where they are. Cameras (with their sweep), lasers and the fuse box are drawn.
import sys, os, re, json, glob, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
from burglar import frames as burglar_frames, PAL
P, ROOM, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
NIGHT = '--night' in sys.argv
VIEW = None
if '--view' in sys.argv: VIEW = tuple(int(v) for v in sys.argv[sys.argv.index('--view') + 1].split(','))
S = 2; WH = 48
def loadyy(p):
    t = open(p).read(); t = re.sub(r',(\s*[}\]])', r'\1', t); return json.loads(t)
def sheet(n): return Image.open(glob.glob(f'{P}/sprites/{n}/*.png')[0]).convert('RGBA')
FW = sheet('TopDownHouse_FloorsAndWalls'); DW = sheet('TopDownHouse_DoorsAndWindows')
SHEETS = {}
g = open(f'{P}/scripts/scr_style25/scr_style25.gml').read()
CAT = {}
for m in re.finditer(r'(\w+):\s+style25_entry\((\w+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)', g):
    k, var = m.group(1), m.group(2)
    CAT[k] = dict(var=var, sx=int(m.group(3)), sy=int(m.group(4)), w=int(m.group(5)), h=int(m.group(6)), foot=int(m.group(7)), flat=False, light=None)
for m in re.finditer(r'_cat\.(\w+)\.flat\s*=\s*true', g): CAT[m.group(1)]['flat'] = True
for m in re.finditer(r'_cat\.(\w+)\.light\s*=\s*\[(-?\d+),\s*(\d+),\s*(\d+),\s*"(\w+)",\s*(\w+)\]', g):
    if m.group(1) in CAT: CAT[m.group(1)]['light'] = (int(m.group(2)), int(m.group(3)), int(m.group(4)), m.group(5))
VARS = dict(re.findall(r'var\s+(_\w+)\s*=\s*(TopDownHouse_\w+)\s*;', g))
def made_sheet():
    """The furniture painted at runtime (global.s25_made in style25_assets): beds from style25_bed_rows."""
    body = g[g.index('function style25_bed_rows'):g.index('function style25_bed_colours')]
    cb = g[g.index('function style25_bed_colours'):]; cb = cb[:cb.index('\n}')]
    pal = {m.group(1): tuple(int(v) for v in m.group(2, 3, 4)) for m in re.finditer(r'(\w):\s*make_color_rgb\((\d+),\s*(\d+),\s*(\d+)\)', cb)}
    blocks = [re.findall(r'"([^"]*)"', b) for b in re.findall(r'return \[(.*?)\];', body, re.S)]
    im = Image.new('RGBA', (72, 46), (0, 0, 0, 0))
    for ox, rows in ((36, blocks[0]), (0, blocks[1])):   # the double bed is returned first
        for y, row in enumerate(rows):
            for x, c in enumerate(row):
                if c != '.': im.putpixel((ox + x, y), pal[c] + (255,))
    return im
def cat_sheet(e):
    if e['var'] == '_m':
        if '_m' not in SHEETS: SHEETS['_m'] = made_sheet()
        return SHEETS['_m']
    name = VARS.get(e['var'], e['var'])
    if name not in SHEETS: SHEETS[name] = sheet(name)
    return SHEETS[name]
def hsh(x, y): return math.modf(abs(math.sin(x * 12.9898 + y * 78.233) * 43758.5453))[0]
# --- phase F: loot art (scr_loot25): item name -> a crop of TopDownHouse_SmallItems or painted rows
LG = open(f'{P}/scripts/scr_loot25/scr_loot25.gml').read()
_lt = LG[LG.index('function loot25_table'):LG.index('function loot25_art_name')]
LOOT_TABLE = re.findall(r'\["([^"]+)",\s*"(\w+)"\]', _lt)
LOOT_PARTS = {m.group(1): tuple(int(v) for v in m.group(2, 3, 4, 5)) for m in re.finditer(r'case "(\w+)":\s*return loot25_part\((\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)', LG)}
_lc = LG[LG.index('function loot25_colour'):LG.index('function loot25_paint()')]
LOOT_PAL = {m.group(1): tuple(int(v) for v in m.group(2, 3, 4)) for m in re.finditer(r'case "(\w)": return make_color_rgb\((\d+),\s*(\d+),\s*(\d+)\)', _lc)}
_lr = LG[LG.index('function loot25_rows'):]
LOOT_ROWS = {m.group(1): re.findall(r'"([^"]*)"', m.group(2)) for m in re.finditer(r'case "(\w+)":\s*return \[(.*?)\];', _lr, re.S)}
LOOT_ROWS['bag'] = re.findall(r'"([^"]*)"', _lr[_lr.rindex('return ['):])
SMALL = None
def loot_art(name):
    """The art an item shows (loot25_look): an RGBA image in art pixels."""
    global SMALL
    s_ = ' ' + name.lower(); art = 'bag'
    for word, a in LOOT_TABLE:
        if word in s_: art = a; break
    if art in LOOT_PARTS:
        if SMALL is None: SMALL = sheet('TopDownHouse_SmallItems')
        sx, sy, w, h = LOOT_PARTS[art]; return SMALL.crop((sx, sy, sx + w, sy + h))
    rows = LOOT_ROWS[art]; im = Image.new('RGBA', (len(rows[0]), len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != '.': im.putpixel((x, y), LOOT_PAL[c] + (255,))
    return im
snow = Image.new('RGBA', (32, 32), (206, 214, 232, 255))
for x in range(32):
    for y in range(32):
        h = hsh(x, y)
        if h > 0.93: snow.putpixel((x, y), (236, 241, 250, 255))
        elif h < 0.06: snow.putpixel((x, y), (184, 194, 218, 255))
def box(dr, x1, y1, x2, y2, c):
    if x2 > x1 and y2 > y1: dr.rectangle([x1, y1, x2 - 1, y2 - 1], fill=c)
sid = Image.new('RGBA', (32, WH), (62, 48, 46, 255)); d = ImageDraw.Draw(sid)
for py in range(0, WH - 10, 6):
    box(d, 0, py, 32, py + 1, (74, 58, 54)); box(d, 0, py + 5, 32, py + 6, (44, 33, 33)); j = 6 + (((py // 6) * 11) % 26); box(d, j, py, j + 1, py + 5, (44, 33, 33))
box(d, 0, WH - 10, 32, WH, (78, 78, 88))
for yy in (WH - 10, WH - 5, WH - 1): box(d, 0, yy, 32, yy + 1, (50, 50, 58))
for mx in range(0, 32, 8): box(d, mx, WH - 9, mx + 1, WH - 5, (50, 50, 58)); box(d, mx + 4, WH - 4, mx + 5, WH - 1, (50, 50, 58))
room = loadyy(f'{P}/rooms/{ROOM}/{ROOM}.yy')
W, H = room['roomSettings']['Width'], room['roomSettings']['Height']
img = Image.new('RGBA', (W, H), (26, 24, 40, 255)); dr = ImageDraw.Draw(img)
def part(src, sx, sy, w, h, x, y, flip=False):
    if w <= 0 or h <= 0: return
    p = src.crop((int(sx), int(sy), int(sx + w), int(sy + h))).resize((int(w * S), int(h * S)), Image.NEAREST)
    if flip: p = p.transpose(Image.FLIP_LEFT_RIGHT)
    img.alpha_composite(p, (int(x), int(y))) if 0 <= x < W and 0 <= y < H else img.paste(p, (int(x), int(y)), p)
def tile(src, sx, sy, sw, sh, x1, y1, x2, y2):
    cw, ch = sw * S, sh * S
    for cx in range(math.floor(x1 / cw), math.ceil(x2 / cw)):
        for cy in range(math.floor(y1 / ch), math.ceil(y2 / ch)):
            tx1 = max(x1, cx * cw); ty1 = max(y1, cy * ch); tx2 = min(x2, (cx + 1) * cw); ty2 = min(y2, (cy + 1) * ch)
            if tx2 > tx1 and ty2 > ty1: part(src, sx + (tx1 - cx * cw) // S, sy + (ty1 - cy * ch) // S, (tx2 - tx1) // S, (ty2 - ty1) // S, tx1, ty1)
# floor / face tables parsed from the GML so they stay in sync
FLOORS = []
for m in re.finditer(r'string_pos\("(\w+)", _s\)[^{]*\{\s*style25_tile\(([\w.]+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),', g):
    FLOORS.append((m.group(1), m.group(2), int(m.group(3)), int(m.group(4)), int(m.group(5)), int(m.group(6))))
def floor_draw(st, x1, y1, x2, y2):
    s = st.lower()
    for key, var, sx, sy, sw, sh in FLOORS:
        if key in s:
            tile(snow if 's25_snow' in var else FW, sx, sy, sw, sh, x1, y1, x2, y2); return
    box(dr, x1, y1, x2, y2, (90, 70, 60))
FACES = [(m.group(1), int(m.group(2)), int(m.group(3)), int(m.group(4))) for m in re.finditer(r'string_pos\("(\w+)", _s\) > 0[^\n]*return \[_fw, (\d+), (\d+), (\d+)\]', g)]
def face_of(st):
    s = st.lower()
    for key, x, y, w in FACES:
        if key in s: return (FW, x, y, w)
    return (sid, 0, 0, 32)
insts = [i for L in room['layers'] if 'instances' in L for i in L['instances']]
def props(i): return {p['propertyId']['name']: p['value'] for p in i.get('properties', [])}
def rect(i): return (i['x'], i['y'], i['x'] + 32 * i['scaleX'], i['y'] + 32 * i['scaleY'])
walls = [(props(i).get('style', 'siding'), int(float(props(i).get('windows', 0))), *rect(i)) for i in insts if i['objectId']['name'] == 'o_wall25']
def cut(lst, s, t):
    out = []
    for a, b in lst:
        if t <= a or s >= b: out.append((a, b))
        else:
            if s > a: out.append((a, s))
            if t < b: out.append((t, b))
    return out
def wall_open(w, side):
    _, _, x1, y1, x2, y2 = w
    op = [(x1, x2)] if side < 2 else [(y1, y2)]
    for o in walls:
        if o is w: continue
        _, _, ox1, oy1, ox2, oy2 = o
        if side == 0 and oy1 < y1 and oy2 >= y1: op = cut(op, ox1, ox2)
        if side == 1 and oy2 > y2 and oy1 <= y2: op = cut(op, ox1, ox2)
        if side == 2 and ox1 < x1 and ox2 >= x1: op = cut(op, oy1, oy2)
        if side == 3 and ox2 > x2 and ox1 <= x2: op = cut(op, oy1, oy2)
    return op
CAP = (99, 57, 25, 255); EDGE = (58, 32, 14, 255)
def draw_wall(w):
    st, win, x1, y1, x2, y2 = w; h = WH * S; e = S; f = face_of(st)
    for s, t in wall_open(w, 1):
        cw = f[3] * S
        for c in range(math.floor(s / cw), math.ceil(t / cw)):
            a_ = max(s, c * cw); b_ = min(t, (c + 1) * cw)
            if b_ > a_: part(f[0], f[1] + (a_ - c * cw) // S, f[2], (b_ - a_) // S, WH, a_, y2 - h)
        box(dr, s, y2 - h, t, y2 - h + e, EDGE); box(dr, s, y2 - e, t, y2, EDGE); box(dr, s, y2 - h, s + e, y2, EDGE); box(dr, t - e, y2 - h, t, y2, EDGE)
    for k in range(win):
        wx = round((x1 + (x2 - x1) * (k + 0.5) / win) / S) * S
        part(DW, 131, 51, 26, 29, wx - 13 * S, y2 - h + 8 * S)
    box(dr, x1, y1 - h, x2, y2 - h, CAP)
    for a, b in wall_open(w, 0): box(dr, a, y1 - h, b, y1 - h + e, EDGE)
    for a, b in wall_open(w, 2): box(dr, x1, a - h, x1 + e, b - h, EDGE)
    for a, b in wall_open(w, 3): box(dr, x2 - e, a - h, x2, b - h, EDGE)
shadow = Image.new('L', (64, 64), 0); ImageDraw.Draw(shadow).ellipse([4, 4, 60, 60], fill=255); shadow = shadow.filter(ImageFilter.GaussianBlur(6))
def draw_shadow(cx, cy, w, h, a):
    m = shadow.resize((max(1, int(w)), max(1, int(h)))); sh = Image.new('RGBA', m.size, (0, 0, 0, 0)); sh.putalpha(m.point(lambda v: int(v * a)))
    img.alpha_composite(sh, (max(0, int(cx - w / 2)), max(0, int(cy - h / 2))))
draws = []; lights = []; propl = []; warnings = []
for i in insts:
    o = i['objectId']['name']; pr = props(i); x1, y1, x2, y2 = rect(i)
    if o == 'o_floor25':
        st = pr.get('style', 'wood'); draws.append((65 if 'snow' in st.lower() else 60, lambda st=st, a=(x1, y1, x2, y2): floor_draw(st, *a)))
    elif o in ('o_prop25', 'o_decor25'):
        kind = pr.get('kind', 'sofa' if o == 'o_prop25' else 'rug'); key = kind.strip().lower().replace(' ', '_')
        if key not in CAT: warnings.append(f'unknown kind "{kind}" at {x1},{y1}'); key = 'table'
        L = CAT[key]; flip = pr.get('flip', 'False') == 'True'
        ax = round(((x1 + x2) / 2) / S) * S; ay = round(y2 / S) * S
        ax1 = ax - (L['w'] // 2) * S
        r = dict(obj=o, L=L, flip=flip, x1=ax1, y1=ay - L['h'] * S, x2=ax1 + L['w'] * S, y2=ay, depth=55 if L['flat'] else -ay)
        propl.append(r)
        if L['light']:
            ox, oh, rad, col = L['light']; lights.append(((ax1 + r['x2']) / 2 + (-ox if flip else ox) * S, ay - oh * S, rad, col, 1))
    elif o == 'o_light25':
        lights.append((x1, y1, float(pr.get('radius', 80)), pr.get('colour', 'warm'), float(pr.get('intensity', 1))))
for r in propl:
    if r['obj'] == 'o_decor25' and not r['L']['flat']:
        dx = (r['x1'] + r['x2']) / 2; dy = r['y2'] - 1
        for q in propl:
            if q['obj'] == 'o_prop25' and q['x1'] <= dx < q['x2'] and q['y1'] <= dy < q['y2']: r['depth'] = min(r['depth'], q['depth'] - 1)
    def dp(r=r):
        L = r['L']
        if not L['flat']: draw_shadow((r['x1'] + r['x2']) / 2, r['y2'] - max(6, L['foot']) * S * 0.5, (r['x2'] - r['x1']) * 1.0, max(6, L['foot']) * S * 1.25, 0.35)
        part(cat_sheet(L), L['sx'], L['sy'], L['w'], L['h'], r['x1'], r['y1'], r['flip'])
    draws.append((r['depth'], dp))
for w in walls: draws.append((-w[5], lambda w=w: draw_wall(w)))
bur = burglar_frames()['down0']; spr = Image.new('RGBA', (16, 23), (0, 0, 0, 0))
for y, row in enumerate(bur):
    for x, c in enumerate(row):
        if c != '.': spr.putpixel((x, y), PAL[c] + (255,))
# --- phase B: doors (o_door25, drawn shut as at room start) and safes (o_safe), as in scr_doors
WOOD = (145, 80, 39, 255); WOOD_L = (176, 108, 58, 255); WOOD_D = (117, 61, 30, 255); WOOD_O = (78, 45, 23, 255)
def snap(v): return round(v / S) * S
def draw_door(pr, x1, y1, x2, y2):
    h = WH * S; e = S
    if pr.get('vertical', 'False') == 'True':
        cx = snap((x1 + x2) / 2); a, b = cx - 3 * S, cx + 3 * S; t = 46 * S
        box(dr, a, y1 - t, b, y2 - t, WOOD_L); box(dr, a, y2 - t, b, y2, WOOD)
        py = y1 + 12 * S
        while py < y2 - 6 * S: box(dr, a + e, py - t, b - e, py - t + e, WOOD_D); py += 16 * S
        box(dr, a + e, y2 - t + 4 * e, b - e, y2 - t + 5 * e, WOOD_D)
        box(dr, a, y1 - t, a + e, y2, WOOD_O); box(dr, b - e, y1 - t, b, y2, WOOD_O)
        box(dr, a, y1 - t, b, y1 - t + e, WOOD_O); box(dr, a, y2 - t, b, y2 - t + e, WOOD_O); box(dr, a, y2 - e, b, y2, WOOD_O)
        ly = (y1 + y2) / 2 - 46 * S
    else:
        gap = x2 - x1; scx = min(S, gap / 32); fw = 32 * scx; fx = snap((x1 + x2) / 2 - fw / 2); top = y2 - h
        f = face_of(pr.get('style', 'olive'))
        for s_, t_ in ((x1, fx), (fx + fw, x2)):
            if t_ <= s_: continue
            cw = f[3] * S
            for c in range(math.floor(s_ / cw), math.ceil(t_ / cw)):
                a_ = max(s_, c * cw); b_ = min(t_, (c + 1) * cw)
                if b_ > a_: part(f[0], f[1] + (a_ - c * cw) // S, f[2], (b_ - a_) // S, WH, a_, top)
            box(dr, s_, top, t_, top + e, EDGE)
        for sx in (96, 128):
            p_ = DW.crop((sx, 0, sx + 32, 48)).resize((int(fw), 48 * S), Image.NEAREST); img.alpha_composite(p_, (int(fx), int(top)))
        box(dr, x1, y1 - h, x2, y2 - h, CAP); box(dr, x1, y1 - h, x2, y1 - h + e, EDGE)
        ly = y2 - 30 * S
    if pr.get('locked', 'False') == 'True':   # padlock (drawn after the lighting in the game)
        rows = ["..ooo..", ".o...o.", ".o...o.", "ooooooo", "oyyyyyo", "oyyoyyo", "oyyoyyo", "oYYYYYo", "ooooooo"]
        ox = snap((x1 + x2) / 2) - 3 * S; oy = snap(ly) - 4 * S
        cols = {'o': (35, 26, 33, 255), 'y': (255, 214, 74, 255), 'Y': (196, 150, 40, 255)}
        late.append(lambda: [box(dr, ox + c * S, oy + r_ * S, ox + (c + 1) * S, oy + (r_ + 1) * S, cols[ch]) for r_, row in enumerate(rows) for c, ch in enumerate(row) if ch in cols])
def draw_safe(x1, y1, x2, y2):
    x1, x2, y1, y2 = snap(x1), snap(x2), snap(y1), snap(y2); e = S; h = 20 * S
    O = (24, 24, 30, 255); ST = (70, 74, 84, 255); SL = (104, 110, 124, 255); SD = (50, 52, 60, 255)
    draw_shadow((x1 + x2) / 2, y2 - 2, (x2 - x1) * 1.2, 14, 0.4)
    box(dr, x1, y1 - h, x2, y2 - h, SL); box(dr, x1, y2 - h, x2, y2, ST)
    box(dr, x1 + 2 * e, y2 - h + 2 * e, x2 - 2 * e, y2 - 2 * e, SD); box(dr, x1 + 3 * e, y2 - h + 3 * e, x2 - 3 * e, y2 - 3 * e, ST)
    for a in ((x1, y1 - h, x2, y1 - h + e), (x1, y2 - h, x2, y2 - h + e), (x1, y2 - e, x2, y2), (x1, y1 - h, x1 + e, y2), (x2 - e, y1 - h, x2, y2)): box(dr, *a, O)
    dx = snap((x1 + x2) / 2 - 3 * e); dy = y2 - snap(h / 2)
    box(dr, dx - 2 * e, dy - 3 * e, dx + 3 * e, dy + 2 * e, O); box(dr, dx - e, dy - 2 * e, dx + 2 * e, dy + e, (190, 192, 200, 255))
    box(dr, dx, dy - 2 * e, dx + e, dy - e, O); box(dr, dx + 5 * e, dy - 3 * e, dx + 6 * e, dy + 3 * e, (255, 214, 74, 255))
late = []   # drawn after the night lighting (padlocks)
# --- phase C: security cameras, lasers and the fuse box, as in scr_security
BLOCKERS = [w[2:6] for w in walls] + [rect(i) for i in insts if i['objectId']['name'] == 'o_door25']
def ray_len(x, y, ang, rng):
    dx, dy = math.cos(math.radians(ang)), -math.sin(math.radians(ang)); d = 0
    while d < rng:
        px, py = x + dx * d, y + dy * d
        if any(a <= px < c and b <= py < e_ for a, b, c, e_ in BLOCKERS): return d
        d += 2
    return rng
def overlay_poly(pts, rgba):
    ov = Image.new('RGBA', img.size, (0, 0, 0, 0)); ImageDraw.Draw(ov).polygon(pts, fill=rgba); img.alpha_composite(ov)
def draw_cone(x, y, ang, rng, half, rgba):
    pts = [(x, y)]
    for k in range(17):
        a = ang - half + 2 * half * k / 16; L = ray_len(x, y, a, rng)
        pts.append((x + math.cos(math.radians(a)) * L, y - math.sin(math.radians(a)) * L))
    overlay_poly(pts, rgba)
def draw_camera(x1, y1, x2, y2, pr):
    e = S; ox = snap((x1 + x2) / 2); oy = snap(y2 - 40 * S); a = float(pr.get('angle_a', 200))
    box(dr, ox - 2 * e, oy - 4 * e, ox + 2 * e, oy - 3 * e, (86, 90, 102, 255)); box(dr, ox - e, oy - 3 * e, ox + e, oy, (28, 28, 34, 255))
    box(dr, ox - 5 * e, oy, ox + 5 * e, oy + 7 * e, (28, 28, 34, 255)); box(dr, ox - 4 * e, oy + e, ox + 4 * e, oy + 3 * e, (178, 182, 192, 255))
    box(dr, ox - 4 * e, oy + 3 * e, ox + 4 * e, oy + 6 * e, (132, 136, 148, 255))
    lx = ox + round(math.cos(math.radians(a)) * 2) * e
    box(dr, lx - 2 * e, oy + 3 * e, lx + 2 * e, oy + 7 * e, (28, 28, 34, 255)); box(dr, lx - e, oy + 4 * e, lx + e, oy + 6 * e, (40, 70, 110, 255))
def camera_late(x1, y1, x2, y2, pr):
    ex, ey = (x1 + x2) / 2, y2 + 2; a = float(pr.get('angle_a', 200)); b = float(pr.get('angle_b', 340)); rng = float(pr.get('range', 320))
    # the whole sweep, very faint, then the cone at both ends of the sweep
    lo, hi = min(a, b), max(a, b); draw_cone(ex, ey, (lo + hi) / 2, rng, (hi - lo) / 2 + 28, (90, 200, 255, 28))
    draw_cone(ex, ey, a, rng, 28, (90, 200, 255, 50)); draw_cone(ex, ey, b, rng, 28, (90, 200, 255, 50))
    ox = snap((x1 + x2) / 2); oy = snap(y2 - 40 * S); box(dr, ox + 3 * S, oy + S, ox + 4 * S, oy + 2 * S, (255, 40, 40, 255))
def laser_ends(x1, y1, x2, y2):
    if x2 - x1 >= y2 - y1: return (x1, (y1 + y2) / 2, x2, (y1 + y2) / 2)
    return ((x1 + x2) / 2, y1, (x1 + x2) / 2, y2)
def draw_laser_posts(x1, y1, x2, y2, which=(0, 1)):
    ends = laser_ends(x1, y1, x2, y2)
    for px, py in [(ends[0], ends[1]), (ends[2], ends[3])][min(which):max(which) + 1]:
        x, y = snap(px), snap(py); e = S
        box(dr, x - 2 * e, y - 7 * e, x + 2 * e, y, (28, 28, 34, 255)); box(dr, x - e, y - 6 * e, x + e, y - e, (96, 100, 112, 255))
def laser_late(x1, y1, x2, y2, pr):
    bx1, by1, bx2, by2 = laser_ends(x1, y1, x2, y2); bx1, by1, bx2, by2 = snap(bx1), snap(by1) - 4 * S, snap(bx2), snap(by2) - 4 * S
    if pr.get('blink', 'False') == 'True':   # drawn half on (dotted) so you can tell it blinks
        L = math.hypot(bx2 - bx1, by2 - by1); n = int(L // 8)
        for k in range(n):
            t = (4 + 8 * k) / L; cx, cy = bx1 + (bx2 - bx1) * t, by1 + (by2 - by1) * t
            box(dr, cx - 2, cy - 2, cx + 2, cy + 2, (255, 60, 60, 255))
        dr.text(((bx1 + bx2) / 2 - 12, by1 - 16), 'blink', fill=(255, 120, 120, 255))
    else:
        dr.line([(bx1, by1), (bx2, by2)], fill=(255, 60, 60, 255), width=3)
    for x, y in ((bx1, by1), (bx2, by2)): box(dr, x - S, y - S, x + S, y + S, (255, 40, 40, 255))
def draw_fusebox(x1, y1, x2, y2):
    e = S; cx = snap((x1 + x2) / 2); a, b = cx - 6 * e, cx + 6 * e; t, u = snap(y2 - 38 * S), snap(y2 - 22 * S)
    box(dr, a, t, b, u, (28, 28, 34, 255)); box(dr, a + e, t + e, b - e, u - e, (126, 130, 140, 255))
    box(dr, a + 6 * e, t + 3 * e, a + 7 * e, t + 5 * e, (255, 214, 74, 255)); box(dr, a + 5 * e, t + 5 * e, a + 7 * e, t + 6 * e, (255, 214, 74, 255))
    box(dr, b - 4 * e, t + 3 * e, b - e, t + 5 * e, (70, 170, 90, 255))
def draw_board(x1, y1, x2, y2):
    """board_draw (scr_hideout), simplified: frame, cork, the route map, notes and a photo, red pins."""
    e = S; a, b = snap(x1), snap(x2); t, u = snap(y2 - 42 * S), snap(y2 - 16 * S)
    box(dr, a, t, b, u, WOOD_O); box(dr, a + e, t + e, b - e, u - e, WOOD); box(dr, a + 3 * e, t + 3 * e, b - 3 * e, u - 3 * e, (184, 136, 86, 255))
    mx1, mx2, my1, my2 = a + 5 * e, a + 21 * e, t + 5 * e, u - 5 * e
    box(dr, mx1, my1, mx2, my2, (226, 220, 196, 255)); RED = (235, 64, 52, 255)
    box(dr, mx1 + 2 * e, my1 + 2 * e, mx1 + 6 * e, my1 + 6 * e, (140, 170, 120, 255)); box(dr, mx2 - 7 * e, my2 - 6 * e, mx2 - 2 * e, my2 - 2 * e, (140, 170, 120, 255))
    box(dr, mx1 + 3 * e, my2 - 4 * e, mx2 - 9 * e, my2 - 3 * e, RED); box(dr, mx2 - 10 * e, my1 + 4 * e, mx2 - 9 * e, my2 - 3 * e, RED); box(dr, mx2 - 10 * e, my1 + 4 * e, mx2 - 3 * e, my1 + 5 * e, RED)
    nx = a + 24 * e
    box(dr, nx, t + 5 * e, nx + 7 * e, t + 12 * e, (250, 226, 120, 255)); box(dr, nx + 9 * e, t + 6 * e, nx + 17 * e, t + 15 * e, (240, 240, 244, 255))
    box(dr, nx + 10 * e, t + 7 * e, nx + 16 * e, t + 12 * e, (60, 66, 96, 255)); box(dr, nx + 2 * e, u - 10 * e, nx + 10 * e, u - 4 * e, (236, 236, 240, 255))
    dr.line([(mx2 - 3 * e, my1 + e), (nx + 3 * e, t + 5 * e), (nx + 13 * e, t + 6 * e), (nx + 6 * e, u - 10 * e)], fill=RED, width=1)
    for px, py in ((mx2 - 4 * e, my1), (nx + 2 * e, t + 4 * e), (nx + 12 * e, t + 5 * e), (nx + 5 * e, u - 11 * e)): box(dr, px, py, px + 2 * e, py + 2 * e, RED)
COLORS = [(230, 80, 80), (80, 200, 230), (230, 200, 60), (160, 110, 230), (90, 220, 120), (240, 140, 60)]
other_names = {}
for i in insts:
    o = i['objectId']['name']; pr = props(i); x1, y1, x2, y2 = rect(i)
    if o in ('o_floor25', 'o_wall25', 'o_prop25', 'o_decor25', 'o_light25', 'o_world25'): continue
    if o == 'o_item':
        cx, cy = (x1 + x2) / 2, (y1 + y2) / 2; d = -y2
        for q in propl:
            if q['obj'] == 'o_prop25' and q['x1'] <= cx < q['x2'] and q['y1'] <= cy < q['y2']: d = min(d, q['depth'] - 1)
        nm = pr.get('item_name', 'Item')
        # loot25_draw: the art stands with its bottom middle at (snap(cx), snap(cy + 6)), with a shadow;
        # loot25_draw_glint (after the lighting): a faint gold glow
        def item_draw(cx=cx, cy=cy, nm=nm):
            a = loot_art(nm); fx, fy = snap(cx), snap(cy + 6)
            draw_shadow(fx, fy - 1, a.width * S + 6, 8, 0.4)
            img.alpha_composite(a.resize((a.width * S, a.height * S), Image.NEAREST), (int(fx - (a.width // 2) * S), int(fy - a.height * S)))
        def item_glint(cx=cx, cy=cy, nm=nm):
            a = loot_art(nm); fx, fy = snap(cx), snap(cy + 6); r_ = (max(a.width, a.height) * S + 20) / 2
            gl = Image.new('RGBA', img.size, (0, 0, 0, 0)); gy = fy - a.height * S / 2; ImageDraw.Draw(gl).ellipse([fx - r_, gy - r_, fx + r_, gy + r_], fill=(255, 214, 74, 40))
            img.alpha_composite(gl.filter(ImageFilter.GaussianBlur(6)))
        draws.append((d, item_draw))
        late.append(item_glint)
    elif o == 'o_player':
        fcx = (x1 + x2) / 2; fby = y2
        draws.append((-fby, lambda fcx=fcx, fby=fby: (draw_shadow(fcx, fby - 2, 22, 8, 0.45), img.alpha_composite(spr.resize((32, 46), Image.NEAREST), (int(fcx - 16), int(fby - 44))))))
    elif o == 'o_door25':
        draws.append((-y2, lambda a=(x1, y1, x2, y2), pr=pr: draw_door(pr, *a)))
    elif o == 'o_safe':
        # o_safe uses spr_loot: 64x64 with its origin in the middle
        sx1, sy1 = i['x'] - 32 * i['scaleX'], i['y'] - 32 * i['scaleY']
        sx2, sy2 = i['x'] + 32 * i['scaleX'], i['y'] + 32 * i['scaleY']
        draws.append((-sy2, lambda a=(sx1, sy1, sx2, sy2): draw_safe(*a)))
    elif o == 'o_camera25':
        draws.append((-y2 - 1, lambda a=(x1, y1, x2, y2), pr=pr: draw_camera(*a, pr)))
        late.append(lambda a=(x1, y1, x2, y2), pr=pr: camera_late(*a, pr))
    elif o == 'o_laser25':
        if x2 - x1 >= y2 - y1:   # horizontal: both posts sorted together
            draws.append((-y2, lambda a=(x1, y1, x2, y2): draw_laser_posts(*a)))
        else:                    # vertical: the top post (o_laser_post25) sorts by its own y
            draws.append((-y2, lambda a=(x1, y1, x2, y2): draw_laser_posts(*a, which=(1,))))
            draws.append((-y1, lambda a=(x1, y1, x2, y2): draw_laser_posts(*a, which=(0,))))
        late.append(lambda a=(x1, y1, x2, y2), pr=pr: laser_late(*a, pr))
    elif o == 'o_fusebox25':
        draws.append((-y2 - 1, lambda a=(x1, y1, x2, y2): draw_fusebox(*a)))
    elif o == 'o_board25':   # phase F: the hideout's planning board on its wall's face (board_draw in scr_hideout)
        draws.append((-y2 - 1, lambda a=(x1, y1, x2, y2): draw_board(*a)))
    elif o == 'o_stash25':   # phase F: the hideout's stash, drawn like a safe (safe_draw_25)
        draws.append((-y2, lambda a=(x1, y1, x2, y2): draw_safe(*a)))
    elif o == 'o_hideout':   # the planning panel's controller: HUD only
        pass
    elif o == 'o_npc25' and pr.get('kind', 'sleeper').strip().lower() == 'sleeper':
        # Asleep: the lying frame (pillow, head, blanket) as in style25_paint_lying; on a bed
        # (o_prop25 with a bed kind whose art holds the feet) it sorts just in front of the bed.
        fx, fy = snap((x1 + x2) / 2), snap(y2); d = -fy
        for q in propl:
            if q['obj'] == 'o_prop25' and q['L'].get('var') == '_m' and q['x1'] <= fx <= q['x2'] and q['y1'] <= fy <= q['y2']: d = q['depth'] - 1
        def sleeper(fx=fx, fy=fy):
            ox, oy = fx - 12 * S, fy - 22 * S
            box(dr, ox, oy + 7 * S, ox + 12 * S, oy + 23 * S, (35, 26, 33, 255)); box(dr, ox + S, oy + 8 * S, ox + 11 * S, oy + 22 * S, (226, 228, 238, 255))
            box(dr, ox + 2 * S, oy + 10 * S, ox + 11 * S, oy + 20 * S, (238, 190, 150, 255)); box(dr, ox + 2 * S, oy + 10 * S, ox + 6 * S, oy + 20 * S, (122, 78, 48, 255))
            box(dr, ox + 12 * S, oy + 7 * S, ox + 24 * S, oy + 23 * S, (35, 26, 33, 255)); box(dr, ox + 13 * S, oy + 8 * S, ox + 23 * S, oy + 22 * S, (96, 128, 90, 255))
            dr.text((fx - 6, fy - 64), 'zz', fill=(255, 255, 255, 255))
        draws.append((d, sleeper))
    elif o == 'o_exit':
        draws.append((35, lambda a=(x1, y1, x2, y2): (dr.rectangle([a[0], a[1], a[2] - 1, a[3] - 1], outline=(46, 204, 113, 255), width=3), dr.text((a[0] + 4, a[1] + 4), 'EXIT', fill=(46, 204, 113, 255)))))
    else:
        col = COLORS[len(other_names) % len(COLORS)] if o not in other_names else other_names[o]
        other_names[o] = col
        label = o + ('' if not pr else ' ' + ','.join(f'{k}={v}' for k, v in list(pr.items())[:3]))
        draws.append((-y2 - 0.5, lambda a=(x1, y1, x2, y2), col=col, label=label: (dr.rectangle([a[0], a[1], a[2] - 1, a[3] - 1], outline=col + (255,), width=2), dr.text((a[0] + 2, a[1] - 11), label, fill=col + (255,)))))
for dpt, fn in sorted(draws, key=lambda t: -t[0]): fn()
if NIGHT:
    COLS = {'warm': (255, 190, 120), 'fire': (255, 140, 60), 'cool': (140, 170, 255), 'tv': (120, 160, 255), 'white': (255, 245, 230)}
    w_ = next((i for i in insts if i['objectId']['name'] == 'o_world25'), None)
    dk = float(props(w_).get('darkness', 0.75)) if w_ else 0.75
    amb = np.array([255 + (c - 255) * dk for c in (40, 48, 92)]) / 255
    lm = np.zeros((H, W, 3), dtype=np.float32); lm[:] = amb
    yy, xx = np.mgrid[0:H, 0:W]
    for x, y, rad, col, inten in lights:
        R = rad * S; v = np.clip(1 - np.sqrt((xx - x) ** 2 + (yy - y) ** 2) / R, 0, 1) ** 2
        lm += v[..., None] * np.array(COLS.get(col, COLS['warm'])) / 255 * inten
    arr = np.asarray(img).astype(np.float32) / 255; arr[..., :3] *= np.clip(lm, 0, 1)
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), 'RGBA')
dr = ImageDraw.Draw(img)
for fn in late: fn()
if VIEW:
    vx = min(max(0, VIEW[0] - 480), max(0, W - 960)); vy = min(max(0, VIEW[1] - 270), max(0, H - 540))
    img = img.crop((vx, vy, vx + 960, vy + 540))
img.save(OUT)
print(f'saved {OUT} ({W}x{H}), {len(insts)} instances, {len(lights)} lights')
for w in warnings: print('WARNING', w)
if other_names: print('drawn as labelled boxes:', ', '.join(other_names))
