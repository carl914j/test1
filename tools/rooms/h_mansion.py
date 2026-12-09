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
r.add('o_light25', 1480, 300, radius=60, colour='cool', intensity=0.5)

# --- Gallery (x 1056-1904, y 512-784 visible): the laser grid
prop('plant', 1080, 530)
prop('plant', 1880, 530)
laser(1056, 1700, 750)     # bottom beam: gap x 1700-1748 (right)
laser(1748, 1904, 750)
laser(1056, 1180, 670)     # middle beam: gap x 1180-1228 (left)
laser(1228, 1904, 670)
laser(1056, 1700, 590)     # top beam: gap x 1700-1748 (right)
laser(1748, 1904, 590)
r.add('o_light25', 1480, 700, radius=80, colour='cool', intensity=0.6)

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
r.add('o_light25', 1480, 980, radius=80, colour='warm', intensity=0.7)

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
r.add('o_light25', 620, 1500, radius=90, colour='warm', intensity=0.9)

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
r.add('o_light25', 1340, 1420, radius=110, colour='warm', intensity=1)
r.add('o_light25', 1620, 1420, radius=110, colour='warm', intensity=1)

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
r.add('o_light25', 2400, 1500, radius=80, colour='warm', intensity=0.8)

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
r.add('o_light25', 1480, 1850, radius=70, colour='warm')
r.add('o_exit', 1416, 1968, 4.0, 1.0)
r.add('o_player', 1466, 1880)

r.save(order_after='h_apartment')
