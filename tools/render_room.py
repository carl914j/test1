# Renders a 2.5D GameMaker room (one with o_world25) to PNG, following scr_style25's and scr_night25's drawing rules.
# v0.5 (ART_DIRECTION.md): graded sheets, two ambients (inside / outside), floor light pools with bulb halos,
# lit windows, glowing shades / flames / TV / painted decor, darker wall faces and caps. --night prints the
# luminance stats of the image (or of the --view crop) to compare with ART_DIRECTION 1.2.
# usage (from the project folder): python3 tools/render_room.py <project root, usually .> <room name> <out.png> [--night] [--view x,y] [--floor] [--glint] [--cones]
# --cones (1.1 cover shadows): instead of the old wall-only cones, every o_npc25 (sleepers too, dimmer: as if they
# got up; facing from its properties, a patrol on its first route point facing the second, 35 deg, 300 px) and every
# camera (at angle_a) gets its cone by the NEW rule of stealth_cone_draw: 24 rays plus rays at furniture edges, stopped
# by walls, doors, furniture and safes like the sight rule (stealth_line_blocked), with the faint shadow lip behind
# furniture on people's cones (ported in tools/cone_sim.py). Furniture blocks by its foot box.
# --floor (1.0 floor talk): tints the floor by the reach of a walking footstep (floor_noise_at in scr_stealth):
# carpet / rugs 70 px blue, snow 100 / dirt 110 faint blue, wood 120 untinted, tiles 160 orange. Creaky boards
# (o_decor25 "creak board", drawn procedurally in style25_prop_draw) are always drawn; with --floor they get a yellow frame.
# Approximate: it reimplements floors, walls, props/decor (catalog parsed from scr_style25.gml),
# lights, items and the player. Any OTHER object is drawn as a labelled box of its instance rect,
# so new objects still show where they are. Cameras (with their sweep), lasers and the fuse box are drawn.
# 0.5 QA: awake people get their additive vision cone (from where they stand, a patrol from its first route point),
# cameras the cone at one end of the sweep, and lasers a red floor glow in the light map.
import sys, os, re, json, glob, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
from burglar import frames as burglar_frames, PAL
P, ROOM, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
NIGHT = '--night' in sys.argv
VIEW = None
FLOOR = '--floor' in sys.argv   # tint the floor by how far a walking footstep is heard (floor_noise_at, scr_stealth)
GLINT = '--glint' in sys.argv   # draw every creaky board's warning glint (as if the burglar stood next to it)
CONES = '--cones' in sys.argv   # 1.1 cover shadows: every person's and camera's cone by the prop-aware ray rule (tools/cone_sim.py)
if '--view' in sys.argv: VIEW = tuple(int(v) for v in sys.argv[sys.argv.index('--view') + 1].split(','))
S = 2; WH = 48
def loadyy(p):
    t = open(p).read(); t = re.sub(r',(\s*[}\]])', r'\1', t); return json.loads(t)
OUTL = {(0x3e,0x0e,0x0e),(0x4e,0x2d,0x17),(0x63,0x39,0x19),(0x4b,0x2a,0x10),(0x3e,0x18,0x1b),(0x4f,0x1c,0x16),(0x47,0x19,0x0f),(0x56,0x46,0x02)}
def grade(im):
    """style25_grade_colour (scr_night25): outlines -> INK, lavender glass -> night glass, the rest 45 % less colour, x0.88."""
    a = np.asarray(im).astype(np.float32); rgb = a[..., :3].copy()
    L = (rgb @ np.array([0.299, 0.587, 0.114]))[..., None]
    out = (rgb + (L - rgb) * 0.45) * 0.88
    glass = (rgb[..., 2] > rgb[..., 0] + 10) & (rgb[..., 2] > rgb[..., 1] + 10) & (L[..., 0] > 110)
    out[glass] = np.array([58, 66, 96]) + (L[glass] - 150) * 0.35
    keys = (a[..., 0].astype(int) << 16) | (a[..., 1].astype(int) << 8) | a[..., 2].astype(int)
    ol = np.isin(keys, [(r << 16) | (g << 8) | b for r, g, b in OUTL])
    out[ol] = np.array([28, 18, 21])
    a[..., :3] = np.clip(np.round(out), 0, 255); return Image.fromarray(a.astype(np.uint8), 'RGBA')
def sheet(n):
    im = Image.open(glob.glob(f'{P}/sprites/{n}/*.png')[0]).convert('RGBA')
    return grade(im) if n in ('TopDownHouse_FurnitureState1', 'TopDownHouse_FloorsAndWalls', 'TopDownHouse_DoorsAndWindows', 'TopDownHouse_SmallItems') else im
FW = sheet('TopDownHouse_FloorsAndWalls'); DW = sheet('TopDownHouse_DoorsAndWindows')
SHEETS = {}
g = open(f'{P}/scripts/scr_style25/scr_style25.gml').read()
NG = open(f'{P}/scripts/scr_night25/scr_night25.gml').read()
CAT = {}
for m in re.finditer(r'(\w+):\s+style25_entry\((\w+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)', g):
    k, var = m.group(1), m.group(2)
    CAT[k] = dict(var=var, sx=int(m.group(3)), sy=int(m.group(4)), w=int(m.group(5)), h=int(m.group(6)), foot=int(m.group(7)), flat=False, light=None, hang=0, emit=[], wedge=0, light_k=1.0, key=k)
for m in re.finditer(r'_cat\.(\w+)\.flat\s*=\s*true', g): CAT[m.group(1)]['flat'] = True
for m in re.finditer(r'_cat\.(\w+)\.light\s*=\s*\[(-?\d+),\s*(\d+),\s*(\d+),\s*"(\w+)",\s*(\w+)\]', g):
    if m.group(1) in CAT: CAT[m.group(1)]['light'] = (int(m.group(2)), int(m.group(3)), int(m.group(4)), m.group(5))
for m in re.finditer(r'_cat\.(\w+)\.(hang|wedge)\s*=\s*(\d+)', g): CAT[m.group(1)][m.group(2)] = int(m.group(3))
for m in re.finditer(r'_cat\.(\w+)\.light_k\s*=\s*([\d.]+)', g): CAT[m.group(1)]['light_k'] = float(m.group(2))
for m in re.finditer(r'_cat\.(\w+)\.emit\s*=\s*\[(.*)\];', g):
    CAT[m.group(1)]['emit'] = [[int(v) if re.fullmatch(r'-?\d+', v) else v.strip('"') for v in re.findall(r'"\w+"|-?\d+', part)] for part in re.findall(r'\[([^\[\]]*)\]', m.group(2))]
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
DEC = NG[NG.index('function style25_decor_colour'):NG.index('function style25_decor_glows')]
DEC_PAL = {m.group(1): tuple(int(v) for v in m.group(2, 3, 4)) for m in re.finditer(r'case "(\w)": return make_color_rgb\((\d+),\s*(\d+),\s*(\d+)\)', DEC)}
DEC_GLOWS = re.search(r'string_pos\(_c, "(\w+)"\)', NG).group(1)
_dr = NG[NG.index('function style25_decor_rows'):NG.index('function style25_flame_rows')]
DEC_ROWS = {}
for m in re.finditer(r'((?:case "\w+":\s*)+)return \[(.*?)\];', _dr, re.S):
    for k in re.findall(r'case "(\w+)"', m.group(1)): DEC_ROWS[k] = re.findall(r'"([^"]*)"', m.group(2))
_fr = NG[NG.index('function style25_flame_rows'):NG.index('function style25_paint_decor_rows')]
FLAME = [re.findall(r'"([^"]*)"', b) for b in re.findall(r'return \[(.*?)\];', _fr, re.S)]
def paint_rows(rows, pal, mode=0):
    """style25_paint_decor_rows: mode 0 all pixels, 1 only glowing ones, 2 a 3x3 halo (alpha 0.35) around glowing ones."""
    im = Image.new('RGBA', (len(rows[0]) + 2, len(rows) + 2), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c == '.': continue
            gl = c in DEC_GLOWS
            if mode == 0 or (mode == 1 and gl): im.putpixel((x + 1, y + 1), pal[c] + (255,))
            elif mode == 2 and gl:
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1): im.putpixel((x + 1 + dx, y + 1 + dy), pal[c] + (89,))
    return im
def decor_sheet(mode):
    """global.s25_decor (0) / _emit (1) / _glow (2): every catalog kind with sprite -2 at its sx, sy."""
    im = Image.new('RGBA', (256, 64), (0, 0, 0, 0))
    for k, e in CAT.items():
        if e['var'] == '_d':
            p_ = paint_rows(DEC_ROWS[k], DEC_PAL, mode)
            im.alpha_composite(p_.crop((1, 1, e['w'] + 1, e['h'] + 1)), (e['sx'], e['sy']))
    return im
DECOR_EMIT = None
def cat_sheet(e):
    if e['var'] == '_d':
        if '_d' not in SHEETS: SHEETS['_d'] = decor_sheet(0)
        return SHEETS['_d']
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
snow = Image.new('RGBA', (32, 32), (196, 200, 214, 255))   # style25_assets: SNOW, specks, drifts
for x in range(32):
    for y in range(32):
        h = hsh(x, y); drift = 0.5 + 0.5 * (math.sin(x * 2 * math.pi * 2 / 32) * math.sin(y * 2 * math.pi / 32) * 0.6 + 0.4 * math.sin(2 * math.pi * (x + 2 * y) / 32))
        if h > 0.93: snow.putpixel((x, y), (226, 230, 240, 255))
        elif h < 0.06: snow.putpixel((x, y), (164, 170, 190, 255))
        elif drift > 0.8: snow.putpixel((x, y), (176, 180, 198, 255))
dirt = Image.new('RGBA', (32, 32), (112, 86, 92, 255))   # style25_assets: bare frozen dirt
for x in range(32):
    for y in range(32):
        h = hsh(x + 40, y + 17)
        if h > 0.95: dirt.putpixel((x, y), (150, 140, 156, 255))
        elif h < 0.08: dirt.putpixel((x, y), (78, 58, 64, 255))
        elif h < 0.12: dirt.putpixel((x, y), (132, 108, 112, 255))
def outdoor_style(st): return 'snow' in st.lower() or 'dirt' in st.lower()
def box(dr, x1, y1, x2, y2, c):
    if x2 > x1 and y2 > y1: dr.rectangle([x1, y1, x2 - 1, y2 - 1], fill=c)
sid = Image.new('RGBA', (32, WH), (78, 52, 44, 255)); d = ImageDraw.Draw(sid)   # WOOD_EXT, _HI, _LO; STONE, MORTAR
for py in range(0, WH - 10, 6):
    box(d, 0, py, 32, py + 1, (96, 66, 54)); box(d, 0, py + 5, 32, py + 6, (40, 26, 26)); j = 6 + (((py // 6) * 11) % 26); box(d, j, py, j + 1, py + 5, (40, 26, 26))
box(d, 0, WH - 10, 32, WH, (62, 56, 62))
for yy in (WH - 10, WH - 5, WH - 1): box(d, 0, yy, 32, yy + 1, (34, 28, 34))
for mx in range(0, 32, 8): box(d, mx, WH - 9, mx + 1, WH - 5, (34, 28, 34)); box(d, mx + 4, WH - 4, mx + 5, WH - 1, (34, 28, 34))
room = loadyy(f'{P}/rooms/{ROOM}/{ROOM}.yy')
W, H = room['roomSettings']['Width'], room['roomSettings']['Height']
img = Image.new('RGBA', (W, H), (40, 38, 50, 255)); dr = ImageDraw.Draw(img)   # VOID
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
            tile(snow if 's25_snow' in var else (dirt if 's25_dirt' in var else FW), sx, sy, sw, sh, x1, y1, x2, y2); return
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
CAP = (52, 44, 56, 255); EDGE = (16, 11, 14, 255); CAPHI = (78, 64, 74, 255)
WINS = []   # (window centre x, its top y, outside wall?, wall foot y): for the light map and the lit windows
_FT = {}
def face_tint(src):
    """Inner wall faces are drawn with colour (150,138,150): about 0.57 as bright, slightly cool."""
    k = id(src)
    if k not in _FT:
        a = np.asarray(src).astype(np.float32).copy(); a[..., :3] *= np.array([150, 138, 150]) / 255; _FT[k] = Image.fromarray(a.astype(np.uint8), 'RGBA')
    return _FT[k]
def shade_box(x1, y1, x2, y2, col, a):
    if x2 <= x1 or y2 <= y1: return
    ov = Image.new('RGBA', (int(x2 - x1), int(y2 - y1)), col + (int(round(255 * a)),)); img.alpha_composite(ov, (int(x1), int(y1)))
def face_shade(s_, t_, y2):
    """style25_face_shade: the top of the face darkened in bands, a 3-row shadow on the floor under the foot."""
    top = y2 - WH * S
    shade_box(s_, top, t_, top + 16 * S, (20, 14, 18), 0.45); shade_box(s_, top + 16 * S, t_, top + 20 * S, (20, 14, 18), 0.25)
    shade_box(s_, top + 20 * S, t_, top + 24 * S, (20, 14, 18), 0.10)
    for k_, a_ in enumerate((0.40, 0.22, 0.10)): shade_box(s_, y2 + k_ * S, t_, y2 + (k_ + 1) * S, (16, 10, 14), a_)
def is_siding(st): return face_of(st)[0] is sid
def draw_wall(w):
    st, win, x1, y1, x2, y2 = w; h = WH * S; e = S; f = face_of(st); src = f[0] if is_siding(st) else face_tint(f[0])
    runs = wall_open(w, 1)
    for s, t in runs:
        cw = f[3] * S
        for c in range(math.floor(s / cw), math.ceil(t / cw)):
            a_ = max(s, c * cw); b_ = min(t, (c + 1) * cw)
            if b_ > a_: part(src, f[1] + (a_ - c * cw) // S, f[2], (b_ - a_) // S, WH, a_, y2 - h)
    for k in range(win):
        wx = round((x1 + (x2 - x1) * (k + 0.5) / win) / S) * S
        part(DW, 131, 51, 26, 29, wx - 13 * S, y2 - h + 8 * S); WINS.append((wx, y2 - h + 8 * S, is_siding(st), y2))
    for s, t in runs:
        face_shade(s, t, y2)
        box(dr, s, y2 - h, t, y2 - h + e, EDGE); box(dr, s, y2 - h, s + e, y2, EDGE); box(dr, t - e, y2 - h, t, y2, EDGE)
    box(dr, x1, y1 - h, x2, y2 - h, CAP)
    for s, t in runs: box(dr, s, y2 - h - e, t, y2 - h, CAPHI)
    for a, b in wall_open(w, 0): box(dr, a, y1 - h, b, y1 - h + e, EDGE)
    for a, b in wall_open(w, 2): box(dr, x1, a - h, x1 + e, b - h, EDGE)
    for a, b in wall_open(w, 3): box(dr, x2 - e, a - h, x2, b - h, EDGE)
shadow = Image.new('L', (64, 64), 0); ImageDraw.Draw(shadow).ellipse([4, 4, 60, 60], fill=255); shadow = shadow.filter(ImageFilter.GaussianBlur(6))
def draw_shadow(cx, cy, w, h, a, col=(0, 0, 0)):
    m = shadow.resize((max(1, int(w)), max(1, int(h)))); sh = Image.new('RGBA', m.size, col + (0,)); sh.putalpha(m.point(lambda v: int(v * a)))
    img.alpha_composite(sh, (max(0, int(cx - w / 2)), max(0, int(cy - h / 2))))
draws = []; lights = []; propl = []; warnings = []   # lights: (x, pool y, radius, colour, intensity, bulb y)
for i in insts:
    o = i['objectId']['name']; pr = props(i); x1, y1, x2, y2 = rect(i)
    if o == 'o_floor25':
        st = pr.get('style', 'wood'); draws.append((65 if 'snow' in st.lower() else (64 if 'dirt' in st.lower() else 60), lambda st=st, a=(x1, y1, x2, y2): floor_draw(st, *a)))
    elif o in ('o_prop25', 'o_decor25'):
        kind = pr.get('kind', 'sofa' if o == 'o_prop25' else 'rug'); key = kind.strip().lower().replace(' ', '_')
        if key not in CAT: warnings.append(f'unknown kind "{kind}" at {x1},{y1}'); key = 'table'
        L = CAT[key]; flip = pr.get('flip', 'False') == 'True'
        ax = round(((x1 + x2) / 2) / S) * S; ay = round(y2 / S) * S
        ax1 = ax - (L['w'] // 2) * S
        ay2 = ay - L['hang'] * S   # things on a wall are raised up its face (style25_prop_create)
        r = dict(obj=o, L=L, flip=flip, x1=ax1, y1=ay2 - L['h'] * S, x2=ax1 + L['w'] * S, y2=ay2, ay=ay, light=None,
                 depth=55 if L['flat'] else (-ay - 1 if L['hang'] else -ay))
        propl.append(r)
        if L['light']:
            ox, oh, rad, col = L['light']; lx = (ax1 + r['x2']) / 2 + (-ox if flip else ox) * S
            pool, bulb = ay - min(oh, 6) * S, ay - oh * S
            if L['hang']: pool, bulb = ay + 6 * S, r['y1'] + 3 * S
            r['light'] = (lx, pool, rad, col, L['light_k'], bulb); lights.append(r['light'])
    elif o == 'o_light25':
        lights.append((x1, y1, float(pr.get('radius', 80)), pr.get('colour', 'warm'), float(pr.get('intensity', 1)), y1))
for r in propl:
    if r['obj'] == 'o_decor25' and not r['L']['flat'] and not r['L']['hang']:
        dx = (r['x1'] + r['x2']) / 2; dy = r['y2'] - 1
        for q in propl:
            if q['obj'] == 'o_prop25' and q['x1'] <= dx < q['x2'] and q['y1'] <= dy < q['y2']: r['depth'] = min(r['depth'], q['depth'] - 1)
    def dp(r=r):
        L = r['L']
        if L['var'] == '_c':   # a creaky board: drawn with boxes on the art grid (style25_prop_draw, spr -3)
            sy = r['y1'] + S
            shade_box(r['x1'], sy - S, r['x2'], sy, (40, 26, 26), 0.5)
            shade_box(r['x1'], sy, r['x2'], sy + S, (150, 104, 72), 0.8)
            shade_box(r['x1'], sy + S, r['x2'], sy + 2 * S, (40, 26, 26), 0.6)
            shade_box(r['x1'] + 2 * S, sy, r['x1'] + 3 * S, sy + S, (52, 36, 34), 0.85)
            shade_box(r['x2'] - 3 * S, sy, r['x2'] - 2 * S, sy + S, (52, 36, 34), 0.85)
            if FLOOR: late.append(lambda r=r: dr.rectangle([r['x1'] - 4, r['y1'] - 4, r['x2'] + 3, r['y2'] + 3], outline=(255, 222, 96, 255), width=2))
            return
        if not L['flat'] and not L['hang']: draw_shadow((r['x1'] + r['x2']) / 2, r['y2'] - max(6, L['foot']) * S * 0.5, (r['x2'] - r['x1']) * 1.0, max(6, L['foot']) * S * 1.25, 0.45, (10, 6, 10))
        part(cat_sheet(L), L['sx'], L['sy'], L['w'], L['h'], r['x1'], r['y1'], r['flip'])
    draws.append((r['depth'], dp))
for w in walls: draws.append((-w[5], lambda w=w: draw_wall(w)))
def floor_overlay():
    """--floor: the floor tinted by its footstep reach (floor_kind_at: a rug first, then the floor drawn on top)."""
    TINT = {1: ((70, 130, 255), 0.40), 3: ((120, 160, 255), 0.15), 4: ((120, 160, 255), 0.08), 2: ((255, 140, 40), 0.40)}
    def kind_of(st):   # 0 wood, 1 carpet, 2 tile, 3 snow, 4 dirt (style25_floor_draw's order of tests)
        s_ = st.lower()
        for key, k in (('snow', 3), ('dirt', 4), ('light', 0), ('wood', 0), ('carpet', 1), ('pattern', 1), ('tile', 2)):
            if key in s_: return k
        return 0
    km = np.zeros((H, W), np.int8)
    fl = [(65 if 'snow' in props(i).get('style', 'wood').lower() else (64 if 'dirt' in props(i).get('style', 'wood').lower() else 60), props(i).get('style', 'wood'), rect(i))
          for i in insts if i['objectId']['name'] == 'o_floor25']
    for _, st, (a, b, c, d) in sorted(fl, key=lambda t: -t[0]):   # snow first, the indoor floors last (on top)
        km[max(0, int(b)):max(0, int(d)), max(0, int(a)):max(0, int(c))] = kind_of(st)
    for r in propl:
        if r['obj'] == 'o_decor25' and r['L']['flat'] and r['L']['key'].startswith('rug'):
            km[max(0, int(r['y1'])):max(0, int(r['y2'])), max(0, int(r['x1'])):max(0, int(r['x2']))] = 1
    ov = np.zeros((H, W, 4), np.uint8)
    for k, (col, al) in TINT.items():
        m = km == k
        ov[m, :3] = col; ov[m, 3] = int(round(255 * al))
    img.alpha_composite(Image.fromarray(ov, 'RGBA'))
if FLOOR: draws.append((54, floor_overlay))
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
        st = pr.get('style', 'olive'); f = face_of(st); src = f[0] if is_siding(st) else face_tint(f[0])
        for s_, t_ in ((x1, fx), (fx + fw, x2)):
            if t_ <= s_: continue
            cw = f[3] * S
            for c in range(math.floor(s_ / cw), math.ceil(t_ / cw)):
                a_ = max(s_, c * cw); b_ = min(t_, (c + 1) * cw)
                if b_ > a_: part(src, f[1] + (a_ - c * cw) // S, f[2], (b_ - a_) // S, WH, a_, top)
            face_shade(s_, t_, y2); box(dr, s_, top, t_, top + e, EDGE)
        for sx in (96, 128):
            p_ = DW.crop((sx, 0, sx + 32, 48)).resize((int(fw), 48 * S), Image.NEAREST); img.alpha_composite(p_, (int(fx), int(top)))
        box(dr, x1, y1 - h, x2, y2 - h, CAP); box(dr, x1, y1 - h, x2, y1 - h + e, EDGE); box(dr, x1, y2 - h - e, x2, y2 - h, CAPHI)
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
def add_cone(x, y, ang, rng, half, col, a0, a1, edge):
    """An additive vision cone like stealth_cone_draw (0.5 QA): alpha a0 at the eye to a1 at the
    far end, edge lines 2 px wide at alpha edge. Draws onto img right away (call it in `late`)."""
    global img, dr
    pts = [(x, y)]
    for k in range(17):
        a = ang - half + 2 * half * k / 16; L = ray_len(x, y, a, rng)
        pts.append((x + math.cos(math.radians(a)) * L, y - math.sin(math.radians(a)) * L))
    m = Image.new('L', img.size, 0); ImageDraw.Draw(m).polygon(pts, fill=255)
    e_ = Image.new('L', img.size, 0); ImageDraw.Draw(e_).line([pts[1], pts[0], pts[-1]], fill=255, width=2)
    H_, W_ = img.size[1], img.size[0]; yy_, xx_ = np.mgrid[0:H_, 0:W_]
    d = np.clip(np.hypot(xx_ - x, yy_ - y) / rng, 0, 1)
    al = (np.asarray(m) / 255.0) * (a0 + (a1 - a0) * d) + (np.asarray(e_) / 255.0) * edge
    arr = np.asarray(img).astype(np.float32); arr[..., :3] += al[..., None] * np.array(col, dtype=np.float32)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA'); dr = ImageDraw.Draw(img)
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
    lo, hi = min(a, b), max(a, b); draw_cone(ex, ey, (lo + hi) / 2, rng, (hi - lo) / 2 + 28, (90, 200, 255, 14))
    if not CONES: add_cone(ex, ey, a, rng, 28, (90, 200, 255), 0.08, 0.02, 0.30)   # security_draw_cones (additive, 0.5)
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
    elif o == 'o_npc25':
        # Awake people: their vision cone (stealth_cone_draw, additive since 0.5 QA) from the feet
        # centre (a patrol: its first route point, facing the second); the person is a labelled box.
        k_ = pr.get('kind', 'sleeper').strip().lower(); fx, fy = (x1 + x2) / 2, y2 - 6
        ang = {'up': 90, 'left': 180, 'right': 0}.get(pr.get('facing', 'down').strip().lower(), 270)
        pts_ = [q.split(',') for q in pr.get('route', '').split(';') if q.count(',') >= 1]
        if k_ == 'patrol' and len(pts_) >= 2:
            fx, fy = float(pts_[0][0]), float(pts_[0][1]); ang = math.degrees(math.atan2(-(float(pts_[1][1]) - fy), float(pts_[1][0]) - fx))
        if not CONES: late.append(lambda fx=fx, fy=fy, ang=ang: add_cone(fx, fy, ang, 300, 35, (255, 220, 140), 0.10, 0.02, 0.30))
        draws.append((-fy - 6, lambda fx=fx, fy=fy, k_=k_: (dr.rectangle([fx - 11, fy - 46, fx + 11, fy + 6], outline=(240, 140, 60, 255), width=2), dr.text((fx - 14, fy - 58), k_, fill=(240, 140, 60, 255)))))
    elif o == 'o_exit':
        draws.append((35, lambda a=(x1, y1, x2, y2): (dr.rectangle([a[0], a[1], a[2] - 1, a[3] - 1], outline=(46, 204, 113, 255), width=3), dr.text((a[0] + 4, a[1] + 4), 'EXIT', fill=(46, 204, 113, 255)))))
    else:
        col = COLORS[len(other_names) % len(COLORS)] if o not in other_names else other_names[o]
        other_names[o] = col
        label = o + ('' if not pr else ' ' + ','.join(f'{k}={v}' for k, v in list(pr.items())[:3]))
        draws.append((-y2 - 0.5, lambda a=(x1, y1, x2, y2), col=col, label=label: (dr.rectangle([a[0], a[1], a[2] - 1, a[3] - 1], outline=col + (255,), width=2), dr.text((a[0] + 2, a[1] - 11), label, fill=col + (255,)))))
for dpt, fn in sorted(draws, key=lambda t: -t[0]): fn()
def falloff(t): return 0.6 * np.clip(1 - t, 0, 1) ** 2 + 0.4 * np.clip(1 - t / 0.35, 0, 1) ** 2   # style25_falloff
def lum_stats(im):
    a = np.asarray(im.convert('RGB')).astype(np.float32); L = a @ np.array([0.299, 0.587, 0.114])
    return L.mean(), [float(np.percentile(L, q)) for q in (10, 50, 90, 99)]
if NIGHT:
    # --- the light map (style25_light_map in scr_night25)
    COLS = {'warm': (255, 176, 96), 'fire': (255, 150, 64), 'cool': (120, 150, 230), 'tv': (110, 150, 255), 'white': (255, 236, 200)}
    w_ = next((i for i in insts if i['objectId']['name'] == 'o_world25'), None)
    dk = float(props(w_).get('darkness', 0.75)) if w_ else 0.75
    K = (1 - min(max(dk, 0), 1)) / 0.25
    AMB_IN = np.minimum(255, np.array([80, 66, 84]) * K) / 255; AMB_OUT = np.minimum(255, np.array([46, 42, 58]) * K) / 255
    lm = np.zeros((H, W, 3), dtype=np.float32); lm[:] = AMB_OUT
    def amb(x1, y1, x2, y2, v): lm[max(0, int(y1)):max(0, int(y2)), max(0, int(x1)):max(0, int(x2))] = v
    for i in insts:
        if i['objectId']['name'] == 'o_floor25' and not outdoor_style(props(i).get('style', 'wood')): amb(*rect(i), AMB_IN)
    for w in walls: amb(w[2], w[3] - WH * S, w[4], w[5], AMB_OUT if is_siding(w[0]) else AMB_IN)
    for i in insts:
        if i['objectId']['name'] == 'o_door25' and props(i).get('vertical', 'False') != 'True':
            x1, y1, x2, y2 = rect(i); amb(x1, y1 - WH * S, x2, y2, AMB_OUT if is_siding(props(i).get('style', 'olive')) else AMB_IN)
    yy, xx = np.mgrid[0:H, 0:W]
    def add_blob(x, y, rx, ry, col, a):
        x0, x1_, y0, y1_ = int(max(0, x - rx)), int(min(W, x + rx + 1)), int(max(0, y - ry)), int(min(H, y + ry + 1))
        if x1_ <= x0 or y1_ <= y0: return
        d = np.sqrt(((xx[y0:y1_, x0:x1_] - x) / rx) ** 2 + ((yy[y0:y1_, x0:x1_] - y) / ry) ** 2)
        lm[y0:y1_, x0:x1_] += falloff(d)[..., None] * np.array(col) / 255 * a
    for x, y, rad, col, inten, by in lights: add_blob(x, y, rad * S, rad * S, COLS.get(col, COLS['warm']), inten)
    for wx, wy, outside, fy in WINS:
        if outside: add_blob(wx, fy + 10 * S, 22 * S, 10 * S, (255, 170, 90), 0.45)
        else: add_blob(wx, fy, 36 * S, 36 * S, (120, 150, 230), 0.18)
    for i in insts:   # the red floor glow under laser beams (style25_laser_light, 0.5 QA): 16 px, (255,40,40) at 0.25
        if i['objectId']['name'] == 'o_laser25':
            bx1, by1, bx2, by2 = laser_ends(*rect(i)); gl = Image.new('L', (W, H), 0)
            ImageDraw.Draw(gl).line([(bx1, by1), (bx2, by2)], fill=255, width=16)
            lm += (np.asarray(gl) / 255.0)[..., None] * np.array([255, 40, 40]) / 255 * 0.25
    for r in propl:   # street lamp wedges (style25_prop_wedge)
        if r['L']['wedge'] and r['light']:
            lx, _, _, col, inten, by = r['light']; c_ = np.array(COLS.get(col, COLS['warm'])) / 255
            fy = r['y2'] + 6 * S; half = r['L']['wedge'] * S / 2
            for y in range(int(by), int(fy)):
                t = (y - by) / max(1, fy - by); hw = half * t; k_ = 0.30 * inten * (1 - 0.5 * t)
                lm[y, int(max(0, lx - hw)):int(min(W, lx + hw))] += c_ * k_
    arr = np.asarray(img).astype(np.float32) / 255; arr[..., :3] *= np.clip(lm, 0, 1)
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), 'RGBA')
    # --- the emissive pass (style25_emissive_pass): halos, lit windows, glowing parts of props
    add = np.zeros((H, W, 3), dtype=np.float32)
    def add_halo(x, y, r, col, a):
        x0, x1_, y0, y1_ = int(max(0, x - r)), int(min(W, x + r + 1)), int(max(0, y - r)), int(min(H, y + r + 1))
        if x1_ <= x0 or y1_ <= y0: return
        d = np.sqrt((xx[y0:y1_, x0:x1_] - x) ** 2 + (yy[y0:y1_, x0:x1_] - y) ** 2) / r
        add[y0:y1_, x0:x1_] += falloff(d)[..., None] * np.array(col) / 255 * a
    for x, y, rad, col, inten, by in lights: add_halo(x, by, min(0.3 * rad, 28) * S, COLS.get(col, COLS['warm']), 0.30 * inten)
    LIT = Image.new('RGBA', (26, 29), (28, 18, 21, 255)); ld = ImageDraw.Draw(LIT)
    box(ld, 1, 1, 25, 28, (92, 58, 40)); box(ld, 3, 3, 23, 25, (60, 38, 28))
    for q in ((3, 3, 12, 13), (14, 3, 23, 13), (3, 16, 12, 25), (14, 16, 23, 25)):
        box(ld, *q, (255, 196, 120)); box(ld, q[0], q[1], q[2], q[1] + 1, (255, 226, 170)); box(ld, q[0], q[1], q[0] + 1, q[3], (255, 226, 170))
    box(ld, 0, 25, 26, 26, (28, 18, 21)); box(ld, 0, 28, 26, 29, (28, 18, 21))
    LIT.putalpha(int(255 * 0.9))
    for wx, wy, outside, fy in WINS:
        if outside:
            img.alpha_composite(LIT.resize((52, 58), Image.NEAREST), (int(wx - 26), int(wy)))
            add_halo(wx, wy + 13 * S, 20 * S, (255, 170, 90), 0.25)
    EMIT = decor_sheet(1); GLOW = decor_sheet(2)
    flame = paint_rows(FLAME[0], DEC_PAL).crop((1, 1, 11, 7))
    for r in propl:
        L = r['L']
        if L['var'] == '_c':   # a creaky board (style25_creak_emit): a faint sheen on the seam, the glint with --glint
            sy = r['y1'] + S
            shade_box(r['x1'] + S, sy, r['x2'] - S, sy + S, (255, 236, 200), 0.10)
            if GLINT:
                shade_box(r['x1'] + 9 * S, sy, r['x1'] + 10 * S, sy + S, (255, 236, 200), 0.9)
                add_halo(r['x1'] + 9.5 * S, sy + 0.5 * S, 5 * S, (255, 236, 200), 0.35)
            continue
        for prt in L['emit']:
            kind = prt[0]
            if kind == 'painted':
                g_ = GLOW.crop((L['sx'], L['sy'], L['sx'] + L['w'], L['sy'] + L['h'])).resize((L['w'] * S, L['h'] * S), Image.NEAREST)
                e_ = EMIT.crop((L['sx'], L['sy'], L['sx'] + L['w'], L['sy'] + L['h'])).resize((L['w'] * S, L['h'] * S), Image.NEAREST)
                if r['flip']: g_ = g_.transpose(Image.FLIP_LEFT_RIGHT); e_ = e_.transpose(Image.FLIP_LEFT_RIGHT)
                ga = np.asarray(g_).astype(np.float32) / 255; x0, y0 = int(r['x1']), int(r['y1'])
                hh, ww = min(ga.shape[0], H - y0), min(ga.shape[1], W - x0)
                if hh > 0 and ww > 0 and x0 >= 0 and y0 >= 0: add[y0:y0 + hh, x0:x0 + ww] += ga[:hh, :ww, :3] * ga[:hh, :ww, 3:4]
                img.alpha_composite(e_, (x0, y0)) if x0 >= 0 and y0 >= 0 else None
                continue
            pw = 10 if kind == 'flame' else prt[3]
            px = (L['w'] - prt[1] - pw) if r['flip'] else prt[1]; x = r['x1'] + px * S; y = r['y1'] + prt[2] * S
            if kind == 'shade':
                src = cat_sheet(L).crop((L['sx'] + prt[1], L['sy'] + prt[2], L['sx'] + prt[1] + prt[3], L['sy'] + prt[2] + prt[4])).resize((prt[3] * S, prt[4] * S), Image.NEAREST)
                if r['flip']: src = src.transpose(Image.FLIP_LEFT_RIGHT)
                sa = np.asarray(src).astype(np.float32) / 255
                add[int(y):int(y) + sa.shape[0], int(x):int(x) + sa.shape[1]] += sa[..., :3] * np.array([255, 176, 96]) / 255 * sa[..., 3:4] * 0.5
            elif kind == 'flame':
                img.alpha_composite(flame.resize((20, 12), Image.NEAREST), (int(x), int(y)))
                add_halo(x + 5 * S, y + 3 * S, 12 * S, (255, 150, 64), 0.35)
            elif kind == 'screen':
                shade_box(x, y, x + prt[3] * S, y + prt[4] * S, (110, 150, 255), 0.6)
    arr = np.asarray(img).astype(np.float32); arr[..., :3] += add * 255
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA')
dr = ImageDraw.Draw(img)
for fn in late: fn()
if CONES:
    # 1.1 cover shadows: the prop-aware cones (stealth_cone_draw), additive, with the shadow lip
    import cone_sim
    G_ = cone_sim.Geo(ROOM); H_, W_ = img.size[1], img.size[0]; yy_, xx_ = np.mgrid[0:H_, 0:W_]
    def cone_new(x, y, ang, rng, half, col, a0, a1, edge, lip):
        global img, dr
        angs, lens, cut, extra = G_.cone(x, y, ang, rng, half, True, lip)
        ends = [(x + math.cos(math.radians(ang + a)) * L, y - math.sin(math.radians(ang + a)) * L) for a, L in zip(angs, lens)]
        m = Image.new('L', img.size, 0); md = ImageDraw.Draw(m)
        for k in range(len(ends) - 1): md.polygon([(x, y), ends[k], ends[k + 1]], fill=255)
        lm_ = Image.new('L', img.size, 0); ld_ = ImageDraw.Draw(lm_)
        for k in range(len(ends) - 1):   # the shadow lip: COVER_LIP_LEN px behind furniture, 0.08 -> 0 (drawn at the mean, 0.04)
            if cut[k] and cut[k + 1]:
                f1 = (ends[k][0] + math.cos(math.radians(ang + angs[k])) * cone_sim.COVER_LIP_LEN, ends[k][1] - math.sin(math.radians(ang + angs[k])) * cone_sim.COVER_LIP_LEN)
                f2 = (ends[k + 1][0] + math.cos(math.radians(ang + angs[k + 1])) * cone_sim.COVER_LIP_LEN, ends[k + 1][1] - math.sin(math.radians(ang + angs[k + 1])) * cone_sim.COVER_LIP_LEN)
                ld_.polygon([ends[k], ends[k + 1], f2, f1], fill=255)
        e_ = Image.new('L', img.size, 0); ImageDraw.Draw(e_).line([ends[0], (x, y), ends[-1]], fill=255, width=2)
        d = np.clip(np.hypot(xx_ - x, yy_ - y) / rng, 0, 1)
        al = (np.asarray(m) / 255.0) * (a0 + (a1 - a0) * d) + (np.asarray(e_) / 255.0) * edge + (np.asarray(lm_) / 255.0) * cone_sim.COVER_LIP_ALPHA * 0.5
        arr = np.asarray(img).astype(np.float32); arr[..., :3] += al[..., None] * np.array(col, dtype=np.float32)
        img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), 'RGBA'); dr = ImageDraw.Draw(img)
        return len(angs), extra
    n_cones = 0
    for lab, x, y, ang, rng, half, lip in cone_sim.watchers(G_):
        if 'angle_b' in lab: continue                       # cameras: one end of the sweep (angle_a)
        if lab.startswith('camera'):
            cone_new(x, y, ang, rng, half, (90, 200, 255), 0.08, 0.02, 0.30, False)
        elif lab.startswith('sleeper'):
            cone_new(x, y, ang, rng, half, (255, 220, 140), 0.05, 0.01, 0.15, True)   # asleep: dimmer, as if they got up
        else:
            cone_new(x, y, ang, rng, half, (255, 220, 140), 0.10, 0.02, 0.30, True)
        n_cones += 1
    print(f'--cones: {n_cones} prop-aware cones drawn')
if VIEW:
    vx = min(max(0, VIEW[0] - 480), max(0, W - 960)); vy = min(max(0, VIEW[1] - 270), max(0, H - 540))
    img = img.crop((vx, vy, vx + 960, vy + 540))
img.save(OUT)
if NIGHT:
    mean, pct = lum_stats(img)
    print('luminance mean %.1f, p10/50/90/99 %s (ART_DIRECTION 1.2 target: mean 26-38, median 20-35, p99 90-130)' % (mean, '/'.join('%.0f' % v for v in pct)))
print(f'saved {OUT} ({W}x{H}), {len(insts)} instances, {len(lights)} lights')
for w in warnings: print('WARNING', w)
if other_names: print('drawn as labelled boxes:', ', '.join(other_names))
