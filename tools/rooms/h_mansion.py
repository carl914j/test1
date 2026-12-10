"""Builds rooms/h_mansion: the BOSS house (hardest), a snowed-in mansion with a diamonds vault.

README - the level and its intended routes
==========================================
Two wings round a central GRAND HALL, a long HALLWAY SPINE across the middle, the VAULT at the
back. Front door (unlocked) in the middle of the front wall, the SERVANTS' DOOR (unlocked) in
the right wall of the utility room. Par 200 s (house_par in scr_score).

  +--------------+-----------------------+--------------------+-------------+
  | LIBRARY      |  DIAMONDS VAULT       | MASTER SUITE       | GUEST ROOM  |
  | rare book,   |  SAFE (diamonds),     | SLEEPER on the bed | SLEEPER on  |
  | painting     |  3 gold items         | necklace, watch    | the bed,    |
  |              +----[LOCKED 4]---[cam1]+                    | laptop      |
  |              | GALLERY: laser grid   |                    |             |
  +---[door]-----+------[archway]--------+---[LOCKED 2]--[cam3]-[door]-----+
  | HALLWAY SPINE  <-- guard 1 (west) -->|<-- guard 2 (east) ------------> |
  +--[arch]---[cam2]-+--[grand arch]-----+---[door]-----------+-------------+
  | DINING HALL      |  GRAND HALL       | KITCHEN            | UTILITY     |
  | silverware,     arch fireplaces,    door butler + maid at | (basement)  |
  | wine             |  chandeliers,     | the table, cash   door fuse box [servants'
  |                  |  candlestick      |                    |             door]
  +------------------+-----[front]-------+--------------------+-------------+
                            EXIT (outside)

The vault approach: the GALLERY in front of the vault door holds three static laser beams
right across it, each with one 48 px gap: the bottom one's gap on the right, the middle one's
on the left, the top one's on the right again - you weave right, left, right and then walk
back left along the top to the vault door (4 pins). CAMERA 1 on the vault wall sweeps the
gallery while you do it.

People and security
  * GUARD 1 (west loop, about 50 s at 60 fps): spine west end (2 s) -> spine middle by the
    gallery archway (1 s) -> down into the grand hall (3 s, facing the front door) -> through
    the arch into the dining hall (2 s) -> up through the dining arch into the spine.
  * GUARD 2 (east loop, about 80 s): spine middle (1 s) -> spine east end (2 s) -> back to the
    kitchen door -> through the kitchen into the utility room (3 s, by the servants' door) ->
    back the same way. The two loops meet in the middle of the spine, right in front of the
    gallery archway: watch both before you go in.
  * BUTLER and MAID talk at the kitchen table: the butler chats 6 s, then glances down for 2 s
    (every 8 s). The maid faces the butler (left), chats 8 s, then glances right for 2 s (every
    10 s), over her shoulder at the utility-room door: coming in from the servants' door, wait
    for her to turn back before you cross the kitchen. Right against the table's top edge is
    their blind spot: stand flush with the table and take the cash from there (a step further
    up you are in their view over the table's corners). Below the table the butler sees you.
  * SLEEPERS in the master suite (double bed) and the guest room (single bed): sneak.
  * CAMERA 1 sweeps the gallery, CAMERA 2 the grand hall (from the spine wall left of the
    grand arch), CAMERA 3 the spine's east end (master suite and guest room doors).
  * FUSE BOX in the utility room: kills all three cameras, every laser in the gallery and the
    lamps. Guard 2 waits 3 s next to it on every loop and hears the click: cut the power while
    he is in the spine, or the far end of the house.

Routes
  1. FRONT, LIT: front door -> grand hall under camera 2 (lit by the chandeliers) -> grand arch
     in a gap of both guards -> gallery: weave the lasers under camera 1 -> vault lock (4 pins).
  2. SERVANTS' DOOR, DARK: walk round the right side of the house in the snow -> utility room
     -> fuse box (while guard 2 is away) -> the gallery's lasers and every camera are dead ->
     through the kitchen behind the talkers' backs (or the spine) -> straight to the vault.
  3. Side loot: library (guard 1 passes its door), dining hall (guard 1's loop), master suite
     (lock, 2 pins, a sleeper), guest room (a sleeper), kitchen (talkers).
  Leave through the front door (or the servants' door and round the house) to the exit.

    python3 tools/rooms/h_mansion.py
"""
import sys
import os
TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # the tools/ folder
sys.path.insert(0, TOOLS)
from gmyy import Room

P = os.path.dirname(TOOLS)   # the GameMaker project folder (the one with test1.yyp)
r = Room(P, 'h_mansion', 3584, 2048)   # same view/port as test25: 960x540 -> 1920x1080

r.add('o_world25', 16, 16)   # night, darkness 0.75 and snow: the defaults


def hwall(x1, x2, y, style, windows=0):
    """A horizontal wall whose foot is the strip y .. y+16."""
    r.rect('o_wall25', x1, y, x2, y + 16, style=style, windows=windows)


def vwall(x, y1, y2, style='olive'):
    """A vertical wall whose foot is the strip x .. x+16 (only its top shows)."""
    r.rect('o_wall25', x, y1, x + 16, y2, style=style)


def prop(kind, ax, ay, flip=False, no_hide=False):
    """Furniture standing with its bottom middle at (ax, ay). no_hide: a wardrobe / cabinet the
    burglar cannot climb into (the spec wants 1-3 hiding spots per house)."""
    kw = {'kind': kind}
    if flip:
        kw['flip'] = True
    if no_hide:
        kw['no_hide'] = True
    r.stand('o_prop25', ax, ay, **kw)


def decor(kind, ax, ay):
    r.stand('o_decor25', ax, ay, kind=kind)


def item(name, value, cx, cy):
    """Loot centred on (cx, cy): a 20x20 block (scale 0.625)."""
    r.add('o_item', cx - 10, cy - 10, 0.625, 0.625, item_name=name, item_value=value)


def laser(x1, x2, y):
    """A static (always on) laser beam across the floor at y, from x1 to x2."""
    r.rect('o_laser25', x1, y - 2, x2, y + 2)


# --- Layout (room pixels)
# Outer walls: top foot y 192-208, bottom foot y 1792-1808, left x 192-208, right x 3376-3392.
# Back row y 208-880 (the spine's top wall has its foot at y 880-896), the spine y 896-1136,
# the spine's bottom wall y 1136-1152, front row y 1152-1792.
# Columns: west wing x 208-1040 | centre x 1056-1904 | east x 1920-2832 | far east x 2848-3376
# (vertical walls at x 1040, 1904 and 2832). In the centre of the back row the vault
# (y 208-496) sits behind the gallery (y 512-880); the vault's front wall has its foot at y 496-512.

# --- Floors
r.rect('o_floor25', 0, 0, 3584, 2048, style='snow')
r.rect('o_floor25', 200, 200, 1048, 888, style='wood')          # library
r.rect('o_floor25', 1048, 200, 1912, 504, style='tiles')        # vault
r.rect('o_floor25', 1048, 504, 1912, 888, style='wood light')   # gallery
r.rect('o_floor25', 1912, 200, 2840, 888, style='carpet')       # master suite
r.rect('o_floor25', 2840, 200, 3384, 888, style='wood light')   # guest room
r.rect('o_floor25', 200, 888, 3384, 1144, style='wood')         # hallway spine
r.rect('o_floor25', 200, 1144, 1048, 1800, style='wood light')  # dining hall
r.rect('o_floor25', 1048, 1144, 1912, 1800, style='carpet')     # grand hall
r.rect('o_floor25', 1912, 1144, 2840, 1800, style='tiles')      # kitchen
r.rect('o_floor25', 2840, 1144, 3384, 1800, style='tiles')      # utility room

# --- Outer walls
hwall(192, 1056, 192, 'panel', windows=3)       # library
hwall(1056, 1904, 192, 'brick')                 # vault: no windows
hwall(1904, 2848, 192, 'stripes', windows=3)    # master suite
hwall(2848, 3392, 192, 'olive', windows=2)      # guest room
vwall(192, 208, 1792, 'siding')                 # left
vwall(3376, 208, 1400, 'siding')                # right: the servants' door y 1400-1528
vwall(3376, 1528, 1792, 'siding')
hwall(192, 1448, 1792, 'siding', windows=5)     # front: the front door x 1448-1512
hwall(1512, 3392, 1792, 'siding', windows=6)

# --- Back row
vwall(1040, 208, 880, 'panel')                  # library | vault and gallery (solid)
vwall(1904, 208, 880, 'brick')                  # vault and gallery | master suite (solid)
vwall(2832, 208, 880)                           # master suite | guest room (solid)
hwall(1056, 1448, 496, 'brick')                 # the vault's front wall: vault door x 1448-1512
hwall(1512, 1904, 496, 'brick')

# --- The spine's top wall (faces look into the spine)
hwall(208, 600, 880, 'panel')          # library door x 600-664
hwall(664, 1416, 880, 'panel')         # gallery archway x 1416-1544
hwall(1544, 2340, 880, 'stripes')      # master suite door x 2340-2404
hwall(2404, 3080, 880, 'stripes')      # guest room door x 3080-3144
hwall(3144, 3376, 880, 'olive')

# --- The spine's bottom wall (faces look into the front row)
hwall(208, 560, 1136, 'panel')         # dining arch x 560-704
hwall(704, 1352, 1136, 'panel')        # grand arch x 1352-1608
hwall(1608, 2340, 1136, 'brick')       # kitchen door x 2340-2404
hwall(2404, 3376, 1136, 'brick')       # (the utility room has no door to the spine)

# --- Front row
vwall(1040, 1152, 1328, 'panel')       # dining | grand hall, arch y 1328-1520
vwall(1040, 1520, 1792, 'panel')
vwall(1904, 1152, 1400, 'brick')       # grand hall | kitchen, door y 1400-1528
vwall(1904, 1528, 1792, 'brick')
vwall(2832, 1152, 1300, 'brick')       # kitchen | utility, door y 1300-1428
vwall(2832, 1428, 1792, 'brick')

# --- Doors (phase B)
r.rect('o_door25', 1448, 1792, 1512, 1808, vertical=False, style='siding')                  # front door
r.rect('o_door25', 3376, 1400, 3392, 1528, vertical=True, style='siding')                   # servants' door
r.rect('o_door25', 1448, 496, 1512, 512, locked=True, pins=4, vertical=False, style='brick')    # VAULT
r.rect('o_door25', 600, 880, 664, 896, vertical=False, style='panel')                       # library
r.rect('o_door25', 2340, 880, 2404, 896, locked=True, pins=2, vertical=False, style='stripes')  # master suite
r.rect('o_door25', 3080, 880, 3144, 896, vertical=False, style='stripes')                   # guest room
r.rect('o_door25', 2340, 1136, 2404, 1152, vertical=False, style='brick')                   # kitchen (spine)
r.rect('o_door25', 1904, 1400, 1920, 1528, vertical=True, style='brick')                    # kitchen (grand hall)
r.rect('o_door25', 2832, 1300, 2848, 1428, vertical=True, style='brick')                    # utility room

# --- Library (x 208-1040, y 208-784 visible; the bottom 96 px hide behind the spine wall)
prop('bookshelf', 260, 254)
prop('bookshelf dark', 350, 252)
prop('bookshelf', 440, 254)
prop('clock', 520, 250)
prop('fireplace', 610, 234)
prop('bookshelf dark', 700, 252)
prop('bookshelf', 790, 254)
prop('bookshelf dark', 880, 252)
prop('plant', 1000, 232)
# Free-standing shelves make two aisles
prop('bookshelf low', 300, 480)
prop('bookshelf low', 370, 480)
prop('bookshelf low', 860, 480)
prop('bookshelf low', 930, 480)
decor('rug', 610, 600)
prop('table', 610, 580)
prop('armchair side', 520, 590)
prop('armchair side', 700, 590, flip=True)
prop('floor lamp', 470, 640)
prop('floor lamp', 760, 640)

# --- Vault (x 1056-1904, y 208-400 visible; its front wall's face hides y 400-496)
prop('bookshelf dark', 1110, 252)       # racks along the walls
prop('bookshelf dark', 1210, 252)
prop('drawers', 1300, 236)
prop('drawers', 1660, 236)
prop('bookshelf dark', 1750, 252)
prop('bookshelf dark', 1850, 252)
decor('rug long', 1480, 380)
# The safe in the middle of the vault: x 1456-1504, y 300-328 (origin in the middle)
r.add('o_safe', 1480, 314, 48 / 64, 28 / 64, item_name='Diamonds', item_value=10000, pins=4)
r.add('o_light25', 1480, 300, radius=51, colour='cool', intensity=0.5)   # v0.5 art: radius 60 x 0.85 (ART_DIRECTION G6)

# --- Gallery (x 1056-1904, y 512-784 visible): the laser grid
prop('plant', 1080, 530)
prop('plant', 1880, 530)
laser(1056, 1700, 750)     # bottom beam: gap x 1700-1748 (right)
laser(1748, 1904, 750)
laser(1056, 1180, 670)     # middle beam: gap x 1180-1228 (left)
laser(1228, 1904, 670)
laser(1056, 1700, 590)     # top beam: gap x 1700-1748 (right)
laser(1748, 1904, 590)
r.add('o_light25', 1480, 700, radius=68, colour='cool', intensity=0.6)   # v0.5 art: radius 80 x 0.85 (ART_DIRECTION G6)

# --- Master suite (x 1920-2832)
prop('wardrobe', 1970, 256)
prop('dresser', 2040, 250)
prop('nightstand', 2130, 240)
decor('table lamp', 2130, 202)
prop('bed double', 2200, 310)           # feet of a sleeper on a bed: ax, ay - 26
prop('nightstand', 2270, 240)
prop('mirror', 2480, 250)
prop('cabinet', 2560, 250, no_hide=True)   # hiding spots: wardrobes 1970 + 3320, cabinet 400
prop('wardrobe', 2780, 256, no_hide=True)
prop('armchair', 2620, 600)
prop('armchair', 2500, 600)
decor('rug', 2200, 520)
prop('floor lamp', 2700, 560)

# --- Guest room (x 2848-3376)
prop('nightstand', 2930, 240)
prop('bed single', 3000, 300)
prop('wardrobe', 3320, 256)
prop('desk', 3200, 480)
prop('chair', 3200, 510)
prop('plant', 2880, 232)

# --- Spine (x 208-3376, y 896-1136; props stand against its top wall)
prop('coat rack', 250, 908)
prop('plant', 520, 912)
prop('drawers', 900, 916)
decor('table lamp', 900, 888)
prop('clock', 1300, 928)
prop('clock', 1660, 928)
prop('mirror', 2000, 926)
prop('plant', 2260, 912)
prop('drawers', 2560, 916)
decor('table lamp', 2560, 888)
prop('plant', 2980, 912)
prop('bookshelf low', 3300, 930)
decor('rug long', 1480, 1090)
r.add('o_light25', 1480, 980, radius=68, colour='warm', intensity=0.7)   # v0.5 art: radius 80 x 0.85 (ART_DIRECTION G6)

# --- Dining hall (x 208-1040, y 1152-1696 visible)
prop('drawers', 300, 1176)              # sideboards
prop('cabinet', 400, 1190)
prop('cabinet', 860, 1190, no_hide=True)
prop('drawers', 960, 1176)
prop('plant', 240, 1170)
decor('rug long', 620, 1580)
prop('table', 574, 1580)
prop('table', 666, 1580)
prop('chair', 500, 1572)
prop('chair', 740, 1572, flip=True)
prop('floor lamp', 260, 1600)
r.add('o_light25', 620, 1500, radius=76, colour='warm', intensity=0.9)   # v0.5 art: radius 90 x 0.85 (ART_DIRECTION G6)

# --- Grand hall (x 1056-1904, y 1152-1696 visible)
prop('fireplace', 1200, 1182)
prop('fireplace', 1760, 1182)
prop('plant', 1100, 1170)
prop('plant', 1860, 1170)
prop('floor lamp', 1290, 1170)
prop('floor lamp', 1670, 1170)
decor('rug', 1480, 1640)
prop('sofa side', 1130, 1330)
prop('armchair side', 1820, 1440, flip=True)
# Two lounge corners by the front door
decor('rug', 1260, 1650)
prop('armchair side', 1190, 1640)
prop('coffee table', 1260, 1620)
prop('armchair side', 1330, 1640, flip=True)
decor('rug', 1700, 1650)
prop('armchair side', 1630, 1640)
prop('coffee table', 1700, 1620)
prop('armchair side', 1770, 1640, flip=True)
# The chandeliers: two big warm pools of light over the middle of the hall
r.add('o_light25', 1340, 1420, radius=94, colour='warm', intensity=1)   # v0.5 art: radius 110 x 0.85 (ART_DIRECTION G6)
r.add('o_light25', 1620, 1420, radius=94, colour='warm', intensity=1)   # v0.5 art: radius 110 x 0.85 (ART_DIRECTION G6)

# --- Kitchen (x 1920-2832, y 1152-1696 visible)
prop('counter', 2040, 1186)
prop('counter', 2200, 1186)
prop('stove', 2500, 1186)
prop('fridge', 2570, 1182)
prop('counter', 2710, 1186)
prop('table', 2400, 1580)
prop('table', 2080, 1460)               # the servants' breakfast table
prop('chair', 2010, 1452)
prop('chair', 2150, 1452, flip=True)
prop('bookshelf low', 2760, 1480)       # the pantry shelf
prop('plant', 1950, 1680)
prop('plant', 2800, 1680)
r.add('o_light25', 2400, 1500, radius=68, colour='warm', intensity=0.8)   # v0.5 art: radius 80 x 0.85 (ART_DIRECTION G6)

# --- Utility room (x 2848-3376, y 1152-1696 visible): the basement-like room, no lamp
prop('bookshelf low', 2900, 1180)
prop('drawers', 3120, 1176)
prop('bookshelf low', 3300, 1180)
prop('bath', 3000, 1640)                # the laundry tub
prop('ironing board', 3200, 1640)

# --- Loot (13 items + the vault safe: $19120 in all)
item('Rare book', 600, 610, 560)        # library reading table
item('Painting', 900, 900, 520)         # library, in front of the far aisle
item('Gold bars', 1500, 1300, 260)      # vault, on the drawers
item('Gold coins', 1200, 1660, 260)     # vault, on the drawers
item('Gold watch', 800, 1600, 380)      # vault, on the rug
item('Necklace', 1200, 2040, 270)       # master suite, in front of the dresser
item('Watch', 700, 2290, 270)           # master suite, in front of the nightstand (by the sleeper)
item('Laptop', 800, 3200, 440)          # guest room desk
item('Silverware', 400, 620, 1560)      # dining table
item('Silver candlestick', 350, 1700, 1600)   # grand hall, the right lounge's coffee table
item('Wine', 300, 960, 1218)            # dining hall, in front of the sideboard (y >= 1212:
                                        # out of reach from the spine through the wall)
item('Cash', 250, 2400, 1560)           # kitchen table, between the talkers
item('Drill', 120, 3200, 1620)          # utility room, on the ironing board

# --- People (stand() takes the feet: bottom middle)
r.stand('o_npc25', 2200, 284, kind='sleeper', facing='down')
r.stand('o_npc25', 3000, 274, kind='sleeper', facing='down', outfit='house')
r.stand('o_npc25', 2320, 1576, kind='talker', facing='right', look_every=6, look_dir='down', outfit='butler')
r.stand('o_npc25', 2480, 1576, kind='talker', facing='left', look_every=8, look_dir='right', outfit='maid')
r.stand('o_npc25', 400, 1046, kind='patrol', facing='left', outfit='guard',
        route='400,1040,2; 1480,1040,1; 1480,1480,3; 632,1440,2; 632,1040,0')
r.stand('o_npc25', 1640, 1046, kind='patrol', facing='right', outfit='guard',
        route='1640,1040,1; 3280,1040,2; 2372,1040,0; 2372,1340,0; 3020,1340,3; 2372,1340,0; 2372,1040,0')

# --- Security (phase C)
# Camera 1 on the vault's front wall, left of the vault door: sweeps the gallery.
r.rect('o_camera25', 1240, 496, 1256, 512, angle_a=250, angle_b=340, sweep_time=3, wait=1, range=420)
# Camera 2 on the spine's bottom wall, left of the grand arch: sweeps the grand hall.
r.rect('o_camera25', 1312, 1136, 1328, 1152, angle_a=250, angle_b=320, sweep_time=4, wait=1, range=480, offset=2)
# Camera 3 on the spine's top wall between the master suite and guest room doors.
r.rect('o_camera25', 2720, 880, 2736, 896, angle_a=190, angle_b=350, sweep_time=5, wait=1, range=400)
# The fuse box on the utility room's top wall (used from the utility room below it). Its click
# (200 px) reaches guard 2's waiting point in the utility room (3020, 1340): about 175 px away.
r.rect('o_fusebox25', 3000, 1136, 3024, 1152)

# --- Porch light, the exit and the burglar
r.add('o_light25', 1480, 1850, radius=60, colour='warm')   # v0.5 art: radius 70 x 0.85 (ART_DIRECTION G6)
r.add('o_exit', 1416, 1968, 4.0, 1.0)
r.add('o_player', 1466, 1880)

# ======================================================================= v0.5 art: dressing
# (art track, ART_DIRECTION G10 / 3.5) Walk-over decor only (o_decor25: it never blocks the
# burglar or the people), plus a few props out in the snow away from the routes.
# Things hung on a wall stand on the FOOT of their wall: (x, the y of the foot's bottom edge).
# Library: pictures between the shelves are covered, so a clock and candles on the reading table
decor('candle', 590, 556)
decor('book open', 626, 562)
decor('wall sconce', 960, 208)
# Master suite: pictures, a candle on the right nightstand, a clock
decor('picture', 2220, 208)                                   # between the windows at 2062 and 2376
decor('picture small', 2650, 208)
decor('candle', 2270, 202)
# Guest room (it had no light): a lamp on the nightstand, a picture, a rug
decor('table lamp', 2930, 202)
decor('picture', 3100, 208)
decor('rug', 3060, 560)
# Spine: pictures along the top wall
decor('picture', 400, 896)
decor('picture', 1100, 896)
decor('picture small', 1880, 896)
decor('picture', 2780, 896)
decor('picture small', 3220, 896)
# Dining hall: candles and plates on the long table, pictures
decor('candle', 590, 1556)
decor('candle', 650, 1556)
# (no decor plate at 620: it sat exactly on the Silverware loot)
decor('picture', 400, 1152)                                   # on the wall x 208-560, not in the dining arch


# ======================================================================= v0.5 art: clutter (G10)
# (art track, review fix) More small things so the rooms get closer to the G10 density: about 1 thing
# per 10,000 room px2 of floor (corridors about half, to keep them clear) and 1 wall-hung item per
# 48 art px of back wall. All o_decor25 (walk-over, never blocks), along the walls, in the corners and
# on tables/desks/dressers, kept away from the patrol routes, the people, the loot, doors, cameras and
# the fuse box. No new lights, so the stealth numbers (style25_light_at) do not change.
# "hung" = on the FOOT of the wall above the room; "on <prop>" = on top of that piece of furniture.
# other (wood) x 200-1048, y 200-888: had 24 of 58
decor('picture small', 388, 208)   # hung
decor('picture', 560, 208)   # hung
decor('picture small', 672, 208)   # hung
decor('picture', 724, 208)   # hung
decor('picture small', 844, 208)   # hung
decor('picture', 992, 208)   # hung
decor('plant small', 282, 462)   # on bookshelf low
decor('vase', 304, 462)   # on bookshelf low
decor('plant small', 352, 462)   # on bookshelf low
decor('vase', 374, 462)   # on bookshelf low
decor('plant small', 842, 462)   # on bookshelf low
decor('vase', 864, 462)   # on bookshelf low
decor('plant small', 912, 462)   # on bookshelf low
decor('vase', 934, 462)   # on bookshelf low
decor('plant small', 1028, 230)   # floor
decor('books', 228, 278)   # floor
decor('box', 964, 238)   # floor
decor('vase', 1028, 302)   # floor
decor('crate', 228, 382)   # floor
decor('plant small', 1028, 390)   # floor
decor('books', 1020, 686)   # floor
decor('box', 236, 686)   # floor
decor('vase', 220, 422)   # floor
decor('crate', 236, 470)   # floor
decor('plant small', 1020, 606)   # floor
decor('books', 220, 590)   # floor
decor('box', 1012, 510)   # floor
decor('plant small', 1020, 566)   # floor
decor('books', 228, 534)   # floor
decor('vase', 556, 230)   # floor
# other (tiles) x 1048-1912, y 200-504: had 10 of 26
decor('picture', 1084, 208)   # hung
decor('wall shelf', 1140, 208)   # hung
decor('picture small', 1204, 208)   # hung
decor('picture', 1256, 208)   # hung
decor('wall clock', 1312, 208)   # hung
decor('picture small', 1368, 208)   # hung
decor('picture', 1420, 208)   # hung
decor('wall shelf', 1476, 208)   # hung
decor('picture small', 1540, 208)   # hung
decor('plant small', 1300, 222)   # on drawers
decor('plant small', 1660, 222)   # on drawers
decor('plant small', 1892, 278)   # floor
decor('books', 1084, 278)   # floor
decor('box', 1348, 230)   # floor
decor('vase', 1604, 230)   # floor
decor('plant small', 1540, 238)   # floor
# other (wood light) x 1048-1912, y 504-888: had 2 of 33
decor('picture', 1084, 512)   # hung
decor('wall shelf', 1140, 512)   # hung
decor('picture small', 1204, 512)   # hung
decor('picture', 1280, 512)   # hung
decor('wall clock', 1336, 512)   # hung
decor('picture small', 1392, 512)   # hung
decor('picture', 1548, 512)   # hung
decor('wall shelf', 1604, 512)   # hung
decor('picture small', 1668, 512)   # hung
# bed (carpet) x 1912-2840, y 200-888: had 17 of 63
decor('picture small', 1940, 208)   # hung
decor('picture small', 2000, 208)   # hung
decor('picture', 2164, 208)   # hung
decor('picture small', 2260, 208)   # hung
decor('picture', 2312, 208)   # hung
decor('picture small', 2424, 208)   # hung
decor('picture', 2476, 208)   # hung
decor('vase', 2030, 232)   # on dresser
decor('books', 2050, 232)   # on dresser
decor('books', 2120, 222)   # on nightstand
decor('books', 2260, 222)   # on nightstand
decor('vase', 2558, 232)   # on cabinet
decor('books', 1932, 230)   # floor
decor('box', 2820, 230)   # floor
decor('plant small', 2820, 270)   # floor
decor('vase', 2732, 230)   # floor
decor('books', 1940, 350)   # floor
decor('box', 2812, 366)   # floor
decor('plant small', 2084, 238)   # floor
decor('vase', 2660, 238)   # floor
decor('books', 2820, 686)   # floor
decor('box', 1948, 686)   # floor
decor('plant small', 2620, 238)   # floor
decor('books', 1940, 622)   # floor
decor('box', 2804, 622)   # floor
decor('plant small', 2820, 470)   # floor
decor('books', 1940, 478)   # floor
decor('box', 2812, 574)   # floor
decor('plant small', 1940, 518)   # floor
decor('vase', 2804, 534)   # floor
decor('books', 2300, 230)   # floor
decor('plant small', 2444, 230)   # floor
decor('vase', 2364, 238)   # floor
# bed (wood light) x 2840-3384, y 200-888: had 9 of 37
decor('picture', 2876, 208)   # hung
decor('picture small', 3036, 208)   # hung
decor('picture', 3144, 208)   # hung
decor('wall clock', 3200, 208)   # hung
decor('books', 2920, 222)   # on nightstand
decor('books', 3356, 230)   # floor
decor('box', 2860, 262)   # floor
decor('plant small', 3260, 230)   # floor
decor('vase', 3364, 326)   # floor
decor('books', 2868, 382)   # floor
decor('box', 3196, 238)   # floor
decor('plant small', 3364, 398)   # floor
decor('vase', 2868, 686)   # floor
decor('books', 3356, 678)   # floor
decor('box', 3052, 230)   # floor
decor('plant small', 3364, 638)   # floor
decor('vase', 3092, 230)   # floor
decor('books', 2860, 590)   # floor
decor('box', 3364, 566)   # floor
# other (wood) x 200-3384, y 888-1144: had 13 of 81
decor('picture', 284, 896)   # hung
decor('wall shelf', 340, 896)   # hung
decor('picture small', 444, 896)   # hung
decor('picture', 496, 896)   # hung
decor('wall clock', 552, 896)   # hung
decor('picture small', 700, 896)   # hung
decor('picture', 752, 896)   # hung
decor('wall shelf', 808, 896)   # hung
decor('picture small', 872, 896)   # hung
decor('picture', 932, 896)   # hung
decor('picture small', 988, 896)   # hung
decor('picture', 1040, 896)   # hung
decor('picture small', 1144, 896)   # hung
decor('picture', 1196, 896)   # hung
decor('picture small', 1252, 896)   # hung
decor('picture small', 1336, 896)   # hung
decor('picture', 1572, 896)   # hung
decor('picture small', 1700, 896)   # hung
decor('picture', 1752, 896)   # hung
decor('wall shelf', 1808, 896)   # hung
decor('picture small', 1920, 896)   # hung
decor('picture', 2044, 896)   # hung
decor('picture small', 2100, 896)   # hung
decor('picture', 2152, 896)   # hung
decor('wall shelf', 2208, 896)   # hung
decor('picture small', 2272, 896)   # hung
decor('picture', 2440, 896)   # hung
decor('picture small', 2496, 896)   # hung
decor('plant small', 3282, 912)   # on bookshelf low
decor('vase', 3304, 912)   # on bookshelf low
decor('plant small', 3364, 918)   # floor
decor('books', 220, 926)   # floor
decor('box', 284, 918)   # floor
decor('vase', 3252, 918)   # floor
decor('crate', 348, 926)   # floor
decor('plant small', 444, 918)   # floor
decor('books', 484, 918)   # floor
decor('box', 3028, 918)   # floor
decor('vase', 2932, 926)   # floor
decor('crate', 724, 926)   # floor
decor('plant small', 788, 918)   # floor
decor('books', 2788, 918)   # floor
decor('box', 828, 918)   # floor
decor('vase', 2668, 926)   # floor
decor('plant small', 932, 926)   # floor
decor('books', 1028, 926)   # floor
decor('box', 2532, 918)   # floor
decor('vase', 2468, 926)   # floor
decor('crate', 1148, 918)   # floor
decor('plant small', 1212, 926)   # floor
decor('books', 1332, 926)   # floor
decor('vase', 2236, 926)   # floor
decor('crate', 1396, 918)   # floor
decor('plant small', 2108, 926)   # floor
decor('books', 1500, 918)   # floor
decor('box', 2068, 926)   # floor
decor('vase', 1540, 918)   # floor
decor('crate', 1956, 926)   # floor
decor('books', 1692, 918)   # floor
decor('box', 1732, 918)   # floor
decor('vase', 1828, 918)   # floor
# other (wood light) x 200-1048, y 1144-1800: had 16 of 55
decor('picture', 236, 1152)   # hung
decor('wall shelf', 292, 1152)   # hung
decor('picture small', 356, 1152)   # hung
decor('wall clock', 440, 1152)   # hung
decor('picture small', 496, 1152)   # hung
decor('picture', 732, 1152)   # hung
decor('wall shelf', 788, 1152)   # hung
decor('plant small', 300, 1162)   # on drawers
decor('vase', 398, 1172)   # on cabinet
decor('teapot', 548, 1550)   # on table (not a plate: plates look like the Silverware loot)
decor('mug', 574, 1550)   # on table
decor('vase', 680, 1550)   # on table (not a plate: plates look like the Silverware loot)
decor('mug', 698, 1550)   # on table
decor('vase', 858, 1172)   # on cabinet
decor('plant small', 960, 1162)   # on drawers
decor('plant small', 1028, 1174)   # floor
decor('books', 220, 1190)   # floor
decor('box', 1020, 1214)   # floor
decor('vase', 228, 1254)   # floor
decor('crate', 1020, 1254)   # floor
decor('books', 324, 1182)   # floor
decor('box', 908, 1182)   # floor
decor('vase', 1028, 1302)   # floor
decor('plant small', 220, 1326)   # floor
decor('books', 220, 1598)   # floor
decor('box', 1020, 1590)   # floor
decor('vase', 436, 1182)   # floor
decor('crate', 804, 1182)   # floor
decor('plant small', 220, 1398)   # floor
decor('books', 220, 1542)   # floor
decor('box', 476, 1174)   # floor
decor('vase', 732, 1182)   # floor
decor('crate', 524, 1174)   # floor
decor('plant small', 692, 1174)   # floor
# other (carpet) x 1048-1912, y 1144-1800: had 18 of 56
decor('picture', 1076, 1152)   # hung
decor('wall shelf', 1132, 1152)   # hung
decor('picture small', 1244, 1152)   # hung
decor('picture', 1636, 1152)   # hung
decor('picture small', 1700, 1152)   # hung
decor('picture small', 1800, 1152)   # hung
decor('picture', 1852, 1152)   # hung
decor('plant small', 1068, 1174)   # floor
decor('books', 1892, 1174)   # floor
decor('box', 1820, 1174)   # floor
decor('vase', 1068, 1270)   # floor
decor('crate', 1084, 1310)   # floor
decor('plant small', 1236, 1182)   # floor
decor('books', 1892, 1598)   # floor
decor('box', 1076, 1598)   # floor
decor('vase', 1700, 1182)   # floor
decor('crate', 1372, 1174)   # floor
decor('plant small', 1580, 1174)   # floor
decor('books', 1540, 1174)   # floor
decor('box', 1436, 1182)   # floor
# kitchen (tiles) x 1912-2840, y 1144-1800: had 13 of 60
decor('picture', 1940, 1152)   # hung
decor('picture small', 2300, 1152)   # hung
decor('picture', 2440, 1152)   # hung
decor('picture small', 2616, 1152)   # hung
decor('picture small', 2804, 1152)   # hung
decor('plate', 2052, 1430)   # on table
decor('mug', 2080, 1430)   # on table
decor('flowers', 2104, 1430)   # on table
decor('plant small', 2742, 1462)   # on bookshelf low
decor('vase', 2764, 1462)   # on bookshelf low
decor('jar', 1948, 1174)   # floor
decor('bottle', 1932, 1598)   # floor
decor('plant small', 2820, 1598)   # floor
decor('box', 2612, 1174)   # floor
decor('jar', 2292, 1174)   # floor
decor('bottle', 2452, 1174)   # floor
# bath (tiles) x 2840-3384, y 1144-1800: had 6 of 35
decor('picture', 2868, 1152)   # hung
decor('wall shelf', 2924, 1152)   # hung
decor('picture small', 3044, 1152)   # hung
decor('picture', 3096, 1152)   # hung
decor('wall clock', 3152, 1152)   # hung
decor('plant small', 2890, 1162)   # on bookshelf low
decor('vase', 2912, 1162)   # on bookshelf low
decor('plant small', 3120, 1162)   # on drawers
decor('plant small', 3282, 1162)   # on bookshelf low
decor('vase', 3304, 1162)   # on bookshelf low
decor('bottle', 3356, 1174)   # floor
decor('jar', 2940, 1174)   # floor
decor('plant small', 3252, 1174)   # floor
decor('box', 2876, 1598)   # floor
decor('bottle', 3348, 1598)   # floor
decor('jar', 3060, 1182)   # floor
decor('plant small', 2868, 1502)   # floor


# ======================================================================= v0.5 art: G10 lights and rugs
# (art track, review fix) ART_DIRECTION G10: at least 2 light sources in every room over 4000 art px2
# and a rug in every room over 3000 art px2. Only walk-over o_decor25, against walls or on furniture,
# away from loot and patrol paths. Mostly candles (light radius 14 art px, fire, they stay lit after
# a power cut), so the stealth light (style25_light_at) only changes in a small spot round each one.
# Vault (only the light over the safe): a candle on the left drawers (behind the Gold bars)
decor('candle', 1306, 200)
# Gallery (only the light at the vault door, no rug): a sconce on the back wall at the right
# end (far from the vault door and camera 1) and a runner from the archway up to the lasers
decor('wall sconce', 1780, 512)
decor('rug long', 1480, 860)
# Guest room (only the lamp by the sleeper): a candle on the desk, right of the Laptop
decor('candle', 3222, 420)
# Kitchen (only the light over the talkers' table, no rug): a candle on the counter, and a rug
# under the empty table on the left (away from the talkers)
decor('candle', 2160, 1150)
decor('rug', 2080, 1484)
# Utility room: G10 exception: dark on purpose. It is the servants'-door route to the fuse box
# (route 2, 'SERVANTS' DOOR, DARK'), so it gets no light. A rug only:
decor('rug oval', 3000, 1700)

# ======================================================================= 1.0 floor talk: creaky boards
# (scr_stealth "floor talk") Loose planks (o_decor25 "creak board"): along the spine from the
# library door to the gallery archway (the way to the vault), one on the spine's east half
# towards the master suite door, and one in the gallery on the top row from the last laser gap
# back left to the vault door. Both guards walk the spine (y 1040). Stepping onto one creaks:
# 140 px walking, 100 px sneaking (tools/reach.py --floor checks where they are).
decor('creak board', 1000, 990)   # spine: library door -> gallery archway
decor('creak board', 1380, 1000)  # spine: just before the gallery archway (guard 1 waits 110 px away)
decor('creak board', 2200, 990)   # spine: towards the master suite door
decor('creak board', 1640, 548)   # gallery: the top row, right gap -> vault door

r.save(order_after='h_apartment')
